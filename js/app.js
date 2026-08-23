// ============================================================
// Application Navigation
// ============================================================

export const SCREENS = {
    DECK_BUILDER: "deck-builder",
    DECK_MANAGER: "deck-manager",
    CARD_COLLECTION: "card-collection"
};

export const DECK_BUILDER_SUBVIEWS = {
    CHARACTER_SELECT: "character-select",
    BUILDER: "builder",
    CHAMBER_SELECT: "chamber-select"
};

const DECK_BUILDER_SUBVIEW_KEY = "deck-builder-subview";

const CURRENT_PAGE_KEY = "current-page";

const SCREEN_TITLES = {
    [SCREENS.DECK_MANAGER]: "My Decks",
    [SCREENS.CARD_COLLECTION]: "Card Collection"
};

let currentScreen = null;
let deckBuilderSubview = DECK_BUILDER_SUBVIEWS.CHARACTER_SELECT;
let appUser = null;
let appInitialized = false;


// ============================================================
// Authentication
// ============================================================

export function getAppUser() {
    return appUser;
}

export function setAppUser(user) {
    appUser = user || null;

    updateNavigationAuthState();
    updateDeckBuilderActions();

    if (!appInitialized) {
        appInitialized = true;

        const savedScreen =
            localStorage.getItem(CURRENT_PAGE_KEY) || SCREENS.DECK_BUILDER;

        showScreen(
            canAccessScreen(savedScreen)
                ? savedScreen
                : SCREENS.DECK_BUILDER
        );
        return;
    }

    if (!appUser && currentScreen !== SCREENS.DECK_BUILDER) {
        showScreen(SCREENS.DECK_BUILDER);
    }
}

function canAccessScreen(screen) {
    if (screen === SCREENS.DECK_BUILDER) {
        return true;
    }

    return !!appUser;
}


// ============================================================
// Initialization
// ============================================================

document.addEventListener("DOMContentLoaded", () => {
    const navigation = document.getElementById("main-navigation");

    navigation?.addEventListener("click", event => {
        const button = event.target.closest("[data-screen]");

        if (!button || button.hidden) {
            return;
        }

        showScreen(button.dataset.screen);
    });

    deckBuilderSubview = localStorage.getItem(DECK_BUILDER_SUBVIEW_KEY);
    if(!deckBuilderSubview) {
        localStorage.setItem(DECK_BUILDER_SUBVIEW_KEY, DECK_BUILDER_SUBVIEWS.CHARACTER_SELECT);
        deckBuilderSubview = DECK_BUILDER_SUBVIEWS.CHARACTER_SELECT;
    }

    updateNavigationAuthState();
    updateDeckBuilderActions();
});


// ============================================================
// Screen Navigation
// ============================================================

export function showScreen(screen) {
    if (!Object.values(SCREENS).includes(screen)) {
        console.error(`Unknown screen: ${screen}`);
        return;
    }

    if (!canAccessScreen(screen)) {
        if (currentScreen !== SCREENS.DECK_BUILDER) {
            showScreen(SCREENS.DECK_BUILDER);
        }

        return;
    }

    const element = document.getElementById(`${screen}-screen`);

    if (!element) {
        console.error(`Screen element not found: ${screen}`);
        return;
    }

    const screenChanged = currentScreen !== screen;

    if (screenChanged) {
        document.querySelectorAll(".app-screen").forEach(screenElement => {
            screenElement.hidden = true;
        });

        element.hidden = false;
        currentScreen = screen;
        localStorage.setItem(CURRENT_PAGE_KEY, screen);
    }

    updateNavigationHighlight();
    updateHeaderTitle();
    updateDeckBuilderActions();

    if (screenChanged) {
        document.dispatchEvent(
            new CustomEvent("screenchange", {
                detail: { screen }
            })
        );
    }
}

export function getCurrentScreen() {
    return currentScreen;
}


// ============================================================
// Deck Building inner views
// ============================================================

export function setDeckBuilderSubview(subview) {
    if (!Object.values(DECK_BUILDER_SUBVIEWS).includes(subview)) {
        return;
    }

    //have to persist this in local storage to survive refreshes
    localStorage.setItem(DECK_BUILDER_SUBVIEW_KEY, subview);
    deckBuilderSubview = subview;

    const characterPage = document.getElementById("character-select-page");
    const builderPage = document.getElementById("deck-builder-page");
    const isCharacterSelect = subview === DECK_BUILDER_SUBVIEWS.CHARACTER_SELECT;

    if (characterPage) {
        characterPage.hidden = !isCharacterSelect;
    }

    if (builderPage) {
        builderPage.hidden = isCharacterSelect;
    }

    document.body.classList.toggle("deck-builder-active", !isCharacterSelect);

    updateHeaderTitle();
    updateDeckBuilderActions();
}

export function getDeckBuilderSubview() {
    return deckBuilderSubview;
}


// ============================================================
// Header and navigation UI
// ============================================================

function updateHeaderTitle() {
    const headerTitle = document.querySelector("header h1");
    if (!headerTitle) {
        return;
    }

    if (currentScreen === SCREENS.DECK_BUILDER) {
        headerTitle.textContent =
            deckBuilderSubview === DECK_BUILDER_SUBVIEWS.CHARACTER_SELECT
                ? "Choose Your Character"
                : "Deck Builder";
        return;
    }

    headerTitle.textContent = SCREEN_TITLES[currentScreen] || "Avatar TCG";
}

function updateNavigationAuthState() {
    document
        .querySelectorAll("#main-navigation [data-screen]")
        .forEach(button => {
            //button.hidden = !canAccessScreen(button.dataset.screen);
            //Right now, the only visible button would be deck builder, and that's unnecessary
            //If adding another screen in the future, restore the above code
            button.hidden = !appUser;
        });

    updateNavigationHighlight();
}

function updateNavigationHighlight() {
    document
        .querySelectorAll("#main-navigation [data-screen]")
        .forEach(button => {
            const selected = button.dataset.screen === currentScreen;
            button.classList.toggle("selected", selected);

            if (selected) {
                button.setAttribute("aria-current", "page");
            } else {
                button.removeAttribute("aria-current");
            }
        });
}

function updateDeckBuilderActions() {
    const actions = document.getElementById("deck-builder-actions");
    const saveButton = document.getElementById("save-deck-button");
    const onBuilder =
        currentScreen === SCREENS.DECK_BUILDER &&
        deckBuilderSubview === DECK_BUILDER_SUBVIEWS.BUILDER;

    if (actions) {
        actions.hidden = !onBuilder;
    }

    if (saveButton) {
        saveButton.hidden = !appUser;
    }

    const activeDecksFilter = document.getElementById("active-decks-filter");
    if(activeDecksFilter) {
        const wasHidden = activeDecksFilter.hidden;
        const noUser = !getAppUser;

        activeDecksFilter.hidden = noUser || (getDeckBuilderSubview() !== DECK_BUILDER_SUBVIEWS.BUILDER);
        if(noUser && activeDecksFilter.hidden && wasHidden !== activeDecksFilter.hidden) {
            const checkbox = activeDecksFilter.querySelector('input[name="active-decks-filter"]');
            if(checkbox) {
                checkbox.checked = false;
                checkbox.dispatchEvent(new Event('change'));
            }
        }
    }

    const collectionFilter = document.getElementById("collection-filter");
    if(collectionFilter) {
        const wasHidden = collectionFilter.hidden;
        collectionFilter.hidden = !appUser;
        if(collectionFilter.hidden && wasHidden !== collectionFilter.hidden) {
            const checkbox = collectionFilter.querySelector('input[name="collection-filter"]');
            if(checkbox) {
                checkbox.checked = false;
                checkbox.dispatchEvent(new Event('change'));
            }
        }
    }

    const characterCollectionFilter = document.getElementById("character-collection-filter");
    if(characterCollectionFilter) {
      const wasHidden = characterCollectionFilter.hidden;
      characterCollectionFilter.hidden = !appUser;
      if(characterCollectionFilter.hidden && wasHidden !== characterCollectionFilter.hidden) {
          const checkbox = characterCollectionFilter.querySelector('input[name="character-collection-filter"]');
          if(checkbox) {
              checkbox.checked = false;
              checkbox.dispatchEvent(new Event('change'));
          }
      }
    }
}

let notificationTimeout = null;
export function showNotification(message, type = "info") {
    const notification = document.getElementById("app-notification");

    if (!notification) {
        console.error("Notification element not found.");
        return;
    }

    // Cancel the previous notification's dismissal timer.
    if (notificationTimeout !== null) {
        clearTimeout(notificationTimeout);
        notificationTimeout = null;
    }

    // Set the message and notification type.
    notification.textContent = message;
    notification.className = type;

    // Show the notification.
    notification.hidden = false;

    // Force the browser to recognize the initial state before
    // adding the visible class so the transition runs.
    requestAnimationFrame(() => {
        notification.classList.add("visible");
    });

    // Automatically dismiss after 5 seconds.
    notificationTimeout = setTimeout(() => {
        notification.classList.remove("visible");

        // Wait for the fade-out transition to finish before hiding it.
        setTimeout(() => {
            notification.hidden = true;
        }, 200);

        notificationTimeout = null;
    }, 5000);
}