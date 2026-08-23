import { supabase } from "./supabase.js";
import { showScreen, SCREENS } from "./app.js";
import { showDeckManager } from "./deckmanager.js";

document.addEventListener("DOMContentLoaded", setupNavigation);

function setupNavigation() {
    const navigation = document.getElementById("main-navigation");
    const myDecksButton = document.getElementById("my-decks-button");

    navigation?.addEventListener("click", event => {
        const button = event.target.closest("[data-screen]");

        if (!button || button.hidden) {
            return;
        }

        if (button.dataset.screen === SCREENS.DECK_MANAGER) {
            showDeckManager();
        } else {
            showScreen(button.dataset.screen);
        }
    });

    myDecksButton?.addEventListener("click", showDeckManager);

    updateNavigationAuthState();

    supabase.auth.onAuthStateChange(() => {
        updateNavigationAuthState();
    });
}

async function updateNavigationAuthState() {
    const {
        data: { session }
    } = await supabase.auth.getSession();

    const loggedIn = !!session?.user;

    document
        .querySelectorAll(
            '#main-navigation [data-screen]:not([data-screen="deck-builder"])'
        )
        .forEach(button => {
            button.hidden = !loggedIn;
        });

    const myDecksButton = document.getElementById("my-decks-button");

    if (myDecksButton) {
        myDecksButton.hidden = !loggedIn;
    }
}