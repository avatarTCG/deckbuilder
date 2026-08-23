import { supabase } from "./supabase.js";
import { setAppUser } from "./app.js";

const authContainer = document.getElementById("auth-container");

const authDialog = document.getElementById("auth-dialog");
const authForm = document.getElementById("auth-form");
const authTitle = document.getElementById("auth-title");
const authDisplayName = document.getElementById("auth-display-name");
const displayNameField = document.getElementById("display-name-field");
const authEmail = document.getElementById("auth-email");
const authPassword = document.getElementById("auth-password");
const authSubmit = document.getElementById("auth-submit");
const authCancel = document.getElementById("auth-cancel");
const authMessage = document.getElementById("auth-error");

let authMode = "login";
let authUIUpdateId = 0;

authForm.addEventListener("submit", handleSubmit);
authCancel.addEventListener("click", closeAuthDialog);

authDialog.addEventListener("click", event => {
    if (event.target === authDialog) {
        closeAuthDialog();
    }
});

supabase.auth.onAuthStateChange((event, session) => {
    setAppUser(session?.user || null);
    updateAuthUI(session);
});

initializeAuth();

function showAuthMessage(message) {
    showAuthFeedback(message, "message");
}

function showAuthPositiveMessage(message) {
    showAuthFeedback(message, "positive");
}

function showAuthError(message) {
    showAuthFeedback(message, "error");
}

function showAuthFeedback(message, type) {
    authMessage.textContent = message;
    if(type === "error") {
        authMessage.className = "auth-error";
    } else if(type === "positive") {
        authMessage.className = "auth-positive";
    } else {
        authMessage.className = "auth-message";
    }

    authMessage.hidden = false;
}

function clearAuthFeedback() {
    authMessage.textContent = "";
    authMessage.className = "auth-error";
    authMessage.hidden = true;
}

function updateAuthDialog() {
    const isLogin = authMode === "login";
    const isReset = authMode === "reset";

    authTitle.textContent = isReset ? "Reset Your Password" : isLogin ? "Log In" : "Create Account";
    authSubmit.textContent = isReset ? "Update Password" : isLogin ? "Log In" : "Create Account";

    authPassword.autocomplete = isLogin ? "current-password" : "new-password";

    displayNameField.hidden = isLogin || isReset;
    authDisplayName.required = !isLogin && !isReset;

    clearAuthFeedback();
}

function openAuthDialog() {
    authMode = "login";
    updateAuthDialog();

    authDisplayName.value = "";
    authEmail.value = "";
    authPassword.value = "";

    authDialog.showModal();

    authEmail.focus();
}


function closeAuthDialog() {
    authDialog.close();
}

async function getUserProfile(userId) {
    const { data, error } = await supabase
        .from("profiles")
        .select("display_name")
        .eq("id", userId)
        .single();

    if (error) {
        console.error("Unable to load user profile:", error);
        return null;
    }

    return data;
}


async function handleLogin() {
    const email = authEmail.value.trim();
    const password = authPassword.value;

    const { error } = await supabase.auth.signInWithPassword({
        email,
        password
    });

    if (error) {
        showAuthError(error.message);
        return;
    }

    closeAuthDialog();
}

async function handleSubmit(event) {
    event.preventDefault();

    clearAuthFeedback();
    authSubmit.disabled = true;

    try {
        if (authMode === "login") {
            await handleLogin();
        }
    } finally {
        authSubmit.disabled = false;
    }
}

async function handleLogout() {
    const { error } = await supabase.auth.signOut();

    if (error) {
        console.error("Unable to log out:", error);
        return;
    }

    setAppUser(null);
}

async function updateAuthUI(session) {
    const updateId = ++authUIUpdateId;

    if (!session) {
        const button = document.createElement("button");

        button.id = "login-button";
        button.type = "button";
        button.textContent = "Log In";

        button.addEventListener("click", openAuthDialog);

        // Only apply this update if it is still the newest one.
        if (updateId !== authUIUpdateId) {
            return;
        }

        authContainer.replaceChildren(button);
        return;
    }

    const profile = await getUserProfile(session.user.id);

    // Another auth state update occurred while we were
    // loading the profile. Discard this outdated update.
    if (updateId !== authUIUpdateId) {
        return;
    }

    const userLabel = document.createElement("span");
    userLabel.className = "auth-user";
    userLabel.textContent =
        profile?.display_name || session.user.email;

    const logoutButton = document.createElement("button");
    logoutButton.id = "logout-button";
    logoutButton.type = "button";
    logoutButton.textContent = "Log Out";

    logoutButton.addEventListener("click", handleLogout);

    authContainer.replaceChildren(userLabel, logoutButton);
}

async function initializeAuth() {
    const {
        data: { session },
        error
    } = await supabase.auth.getSession();

    if (error) {
        console.error("Unable to get authentication session:", error);
        return;
    }

    setAppUser(session?.user || null);
    updateAuthUI(session);
}