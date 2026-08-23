import { supabase } from "./supabase.js";
import {
    showScreen,
    setDeckBuilderSubview,
    getDeckBuilderSubview,
    getAppUser,
    showNotification,
    SCREENS,
    DECK_BUILDER_SUBVIEWS
} from "./app.js";
import { getQuantity, waitForCollection } from "./cardcollection.js";
import { resetCharacterSelectSetFilters, renderCharacters } from "./characterselect.js";
import { getCards, getChambers, getSets } from "./commondata.js";
import { getActiveDecksCardCount, waitForDecks } from "./deckmanager.js";

// ============================================================
// Configuration
// ============================================================
const CARD_IMAGE_PATH = "images/cards/";
const CHAMBER_IMAGE_PATH = "images/chambers/";
const TRAIT_ICON_PATH = "images/icons/traits/";

const MAX_COPIES = 4;
const MIN_DECK_SIZE = 60;

const STORAGE_KEY = "card-game-deck";
const SELECTED_CHARACTER_KEY = "selected-character";
const SELECTED_SETS_KEY = "selected-sets";
const FILTER_COLLECTION_KEY = "filter-collection";
const FILTER_ACTIVE_DECKS_KEY = "filter-active-decks";

const STRIKE_TYPE = "STRIKE";
const ADVANTAGE_TYPE = "ADVANTAGE";
const ALLY_TYPE = "ALLY";

// ============================================================
// Application state
// ============================================================

let selectedChamberCharacter = null;
const deckSortState = {
    STRIKE: {
        sort: "name",
        ascending: true
    },
    ADVANTAGE: {
        sort: "name",
        ascending: true
    },
    ALLY: {
        sort: "name",
        ascending: true
    }
};

const deckSectionOpen = {
    STRIKE: true,
    ADVANTAGE: true,
    ALLY: true
};

let deck = {
    id: null,
    name: "",
    chamber: null,
    cards: {}
};

let eventListenersInitialized = false;

let cards = {};
let chambers = {};
let sets = {};

let cardSetMap = {};
let chamberSetMap = {};

let deckBuilderRestored = false;


document.addEventListener("DOMContentLoaded", async () => {
    if(getAppUser()) {
        await waitForCollection();
        await waitForDecks();
    }

    setupDeckBuilderActions();

    restoreDeckBuilderSubview();
});

document.addEventListener("screenchange", event => {
    if (event.detail.screen !== SCREENS.DECK_BUILDER) {
        return;
    }

    restoreDeckBuilderSubview();
    updateCardQuantities();
    applyCardFilters();

    if(getDeckBuilderSubview() === DECK_BUILDER_SUBVIEWS.CHARACTER_SELECT) {
        renderCharacters();
    }
});


// ============================================================
// Initialization
// ============================================================

export async function initializeDeckBuilder(
    selectedCharacter,
    initialDeck = null
) {
    cards = await getCards();
    chambers = await getChambers();
    sets = await getSets();

    setupEventListeners();

    selectedChamberCharacter =
        selectedCharacter ||
        localStorage.getItem(SELECTED_CHARACTER_KEY);

    if (!selectedChamberCharacter) {
        return false;
    }

    if (initialDeck) {
        deck = {
            id: initialDeck.id ?? null,
            name: typeof initialDeck.name === "string"
                ? initialDeck.name
                : "",
            chamber:
                initialDeck.chamber &&
                initialDeck.chamber.character &&
                initialDeck.chamber.id
                    ? initialDeck.chamber
                    : null,
            cards:
                initialDeck.cards &&
                typeof initialDeck.cards === "object"
                    ? initialDeck.cards
                    : {}
        };

        saveDeckToStorage();
    } else {
        loadSavedDeckFromStorage();
    }

    if(getDeckBuilderSubview === null) {
        setDeckBuilderSubview(DECK_BUILDER_SUBVIEWS.CHARACTER_SELECT);
    }

    const character = chambers[selectedChamberCharacter];
    let deckChanged = false;

    // Give a new/unnamed deck the character's name.
    if (character && !deck.name) {
        deck.name = character.name;
        deckChanged = true;
    }

    // A saved deck must belong to the currently selected character.
    if (
        deck.chamber &&
        deck.chamber.character !== selectedChamberCharacter
    ) {
        deck.chamber = null;
        deckChanged = true;
    }

    if (deckChanged) {
        saveDeckToStorage();
    }

    initializeCardFilters();
    initializeCardSetMap();
    initializeChamberSetMap();
    initializeCardSetFilters();
    initializeDeckInformation();

    renderChambers();
    renderDeck();
    updateDeckInformation();

    return true;
}

async function navigateToDeckBuilder(
    selectedCharacter,
    initialDeck = null
) {
    if (!selectedCharacter) {
        return false;
    }

    localStorage.setItem(
        SELECTED_CHARACTER_KEY,
        selectedCharacter
    );

    showScreen(SCREENS.DECK_BUILDER);
    setDeckBuilderSubview(initialDeck === null ? DECK_BUILDER_SUBVIEWS.CHAMBER_SELECT : DECK_BUILDER_SUBVIEWS.BUILDER);
    deckBuilderRestored = true;

    return await initializeDeckBuilder(
        selectedCharacter,
        initialDeck
    );
}

export async function showDeckBuilder() {
    const selectedCharacter =
        localStorage.getItem(SELECTED_CHARACTER_KEY);

    if (!selectedCharacter) {
        return false;
    }

    return await navigateToDeckBuilder(
        selectedCharacter
    );
}

export async function showDeckBuilderForCharacter(character) {
    return await navigateToDeckBuilder(character);
}


// ============================================================
// Load data
// ============================================================

function resetDeck() {
    deck = {
        id: null,
        name: "",
        chamber: null,
        cards: {}
    };

    selectedChamberCharacter = null;

    selectedTypes = new Set(FILTER_TYPES);
    selectedTraits = new Set();

    localStorage.removeItem(STORAGE_KEY);
    localStorage.removeItem(SELECTED_CHARACTER_KEY);

    document.getElementById("deck-cards").innerHTML = "";
    document.getElementById("selected-chamber").innerHTML = "";
    document.getElementById("available-cards").innerHTML = "";
    document.getElementById("trait-filters").innerHTML = "";
    document.getElementById("deck-header-card-count").textContent = "0 / 60";

    updateDeckInformation();
}

async function restoreDeckBuilderSubview() {
    if (deckBuilderRestored) {
        return;
    }

    deckBuilderRestored = true;

    const selectedCharacter = localStorage.getItem(SELECTED_CHARACTER_KEY);
    if (!selectedCharacter) {
        setDeckBuilderSubview(DECK_BUILDER_SUBVIEWS.CHARACTER_SELECT);
        return;
    }

    if(deck.id === null) {
        //Screen was refreshed, reload deck
        loadSavedDeckFromStorage();
        updateDeckInformation();
    }

    if(deck.chamber === null) {
        //character was selected, but no chamber had been chosen yet
        setDeckBuilderSubview(DECK_BUILDER_SUBVIEWS.CHAMBER_SELECT);
    } else {
        setDeckBuilderSubview(getDeckBuilderSubview());
    }

    await initializeDeckBuilder(selectedCharacter, deck);
}

function setupDeckBuilderActions() {
    const chamberInfoButton = document.getElementById("deck-info-chamber-button");
    const deckInfoButton = document.getElementById("deck-info-info-button");
    const newDeckButton = document.getElementById("new-deck-button");
    const saveDeckButton = document.getElementById("save-deck-button");

    chamberInfoButton?.addEventListener("click", () => {
        chamberInfoButton.classList.toggle("selected", true);
        deckInfoButton.classList.toggle("selected", false);

        showChamberInfo();
    });

    deckInfoButton?.addEventListener("click", () => {
        chamberInfoButton.classList.toggle("selected", false);
        deckInfoButton.classList.toggle("selected", true);

        showDeckInfo();
    });

    newDeckButton?.addEventListener("click", () => {
        resetDeck();
        resetCharacterSelectSetFilters();
        showScreen(SCREENS.DECK_BUILDER);
        setDeckBuilderSubview(DECK_BUILDER_SUBVIEWS.CHARACTER_SELECT);
    });

    saveDeckButton?.addEventListener("click", () => {
        saveDeck();
    });
}

// ============================================================
// Event listeners
// ============================================================

function setupEventListeners() {
    if (eventListenersInitialized) {
        return;
    }

    eventListenersInitialized = true;

    document
        .querySelectorAll('input[name="card-type"]')
        .forEach(checkbox => {
            checkbox.checked = selectedTypes.has(checkbox.value);
            checkbox.addEventListener("change", () => {
                if (checkbox.checked) {
                    selectedTypes.add(checkbox.value);
                } else {
                    selectedTypes.delete(checkbox.value);
                }

                if (deck.chamber) {
                    applyCardFilters();
                } else {
                    renderChambers();
                }
            });
        });
}

// ============================================================
// Deck Chamber / Info
// ============================================================
function showChamberInfo() {
    showInfoView("chamber");
}

function showDeckInfo() {
    showInfoView("deck");
}

function showInfoView(view) {
    const chamberInfo = document.getElementById("current-chamber");
    const deckInfo = document.getElementById("deck-information");

    chamberInfo.classList.toggle("active", view === "chamber");
    deckInfo.classList.toggle("active", view === "deck");
}

function initializeDeckInformation() {
    const deckInfoContainer = document.getElementById("deck-information");
    if (!deckInfoContainer) {
        return;
    }

    deckInfoContainer.innerHTML = "";

    //Average Costs
    const averageCostsContainer = document.createElement("div");
    averageCostsContainer.id = "deck-information-costs";

    const averageCostsTitle = createInfoSectionTitle("Average Costs");
    const averageDeck = createAverageCostElement("Deck", "deck");
    const averageStrike = createAverageCostElement("Strikes", "strikes");
    const averageAdvantage = createAverageCostElement("Advantages", "advantages");
    const averageAllies = createAverageCostElement("Allies", "allies");

    averageCostsContainer.appendChild(averageCostsTitle);
    averageCostsContainer.appendChild(averageDeck);
    averageCostsContainer.appendChild(averageStrike);
    averageCostsContainer.appendChild(averageAdvantage);
    averageCostsContainer.appendChild(averageAllies);

    //Strike Information
    const strikeInfoContainer = document.createElement("div");
    strikeInfoContainer.id = "deck-strike-information";
    strikeInfoContainer.classList.add("deck-two-column-information");

    const strikeInfoTitle = createInfoSectionTitle("Strike Information");
    const averageForce = createTwoColumnInfoElement("Average Force", "deck-average-force");
    const averageIntercept = createTwoColumnInfoElement("Average Intercept", "deck-average-intercept");

    strikeInfoContainer.appendChild(strikeInfoTitle);
    strikeInfoContainer.appendChild(averageForce);
    strikeInfoContainer.appendChild(averageIntercept);

    //Charging information
    const chargingContainer = document.createElement("div");
    chargingContainer.id = "charging-information";
    chargingContainer.classList.add("deck-two-column-information");

    const chargingTitle = createInfoSectionTitle("Charging Information");
    const chargingTotal = createTwoColumnInfoElement("Charging Cards", "charging-total");
    const chargingStrikes = createTwoColumnInfoElement("Charging Strikes", "charging-strikes");
    const chargingAllies = createTwoColumnInfoElement("Charging Allies", "charging-allies");
    const chargingAdvantages = createTwoColumnInfoElement("Total Advantages", "charging-advantages");

    chargingContainer.appendChild(chargingTitle);
    chargingContainer.appendChild(chargingTotal);
    chargingContainer.appendChild(chargingStrikes);
    chargingContainer.appendChild(chargingAllies);
    chargingContainer.appendChild(chargingAdvantages);


    //Add it all to the container
    const averageCostsHeader = document.createElement("h2");
    averageCostsHeader.textContent = "Information";

    deckInfoContainer.appendChild(averageCostsHeader);
    deckInfoContainer.appendChild(averageCostsContainer);
    deckInfoContainer.appendChild(strikeInfoContainer);
    deckInfoContainer.appendChild(chargingContainer);
}

function createInfoSectionTitle(titleText) {
    const container = document.createElement("div");
    container.classList.add("deck-information-section-title");
    container.textContent = titleText;

    return container;
}

function createAverageCostElement(titleText, prepend) {
    const container = document.createElement("div");
    container.classList.add("deck-info-row");

    const title = document.createElement("div");
    title.textContent = titleText;

    const green = document.createElement("div");
    green.id = prepend + "-average-g";
    green.style.color = "#345D2D";
    green.textContent = "0";

    const yellow = document.createElement("div");
    yellow.id = prepend + "-average-y";
    yellow.style.color = "#F2B900";
    yellow.textContent = "0";

    const red = document.createElement("div");
    red.id = prepend + "-average-r";
    red.style.color = "#A2160E";
    red.textContent = "0";

    container.appendChild(title);
    container.appendChild(green);
    container.appendChild(yellow);
    container.appendChild(red);

    return container;
}

function createTwoColumnInfoElement(divTitle, divId) {
    const container = document.createElement("div");
    container.classList.add("deck-info-row");

    const title = document.createElement("div");
    title.textContent = divTitle;

    const value = document.createElement("div");
    value.id = divId;
    value.textContent = "0";

    container.appendChild(title);
    container.appendChild(value);

    return container;
}

function updateDeckInformation() {
    let deckInfo = {
        totalCards: 0,
        averageG: 0,
        averageY: 0,
        averageR: 0,
        typeInfo: {}
    };

    const chargingStrikeIds = ["AME049", "AME050", "AME051", "ANE155", "AME163"];
    const conditionalChargingStrikeIds = ["AME048", "AME164", "AME165"];
    const chargingAllyIds = [];
    const conditionalChargingAllyIds = ["ABK001", "AME121", "AME131"];

    deckInfo = Object.entries(deck.cards).reduce((info, [cardId, quantity]) => {
            const card = cards[cardId];
            if(!card) {
                return info;
            }

            info.totalCards += quantity;

            //Average deck cost
            const cost = card?.cost || {};
            info.averageG += (cost.g || 0) * quantity;
            info.averageY += (cost.y || 0) * quantity;
            info.averageR += (cost.r || 0) * quantity;


            const typeInfo = deckInfo.typeInfo[card.type] ??= {};
            typeInfo.totalCards = (typeInfo.totalCards ?? 0) + quantity;
            typeInfo.averageG = (typeInfo.averageG ?? 0) + ((cost.g ?? 0) * quantity);
            typeInfo.averageY = (typeInfo.averageY ?? 0) + ((cost.y ?? 0) * quantity);
            typeInfo.averageR = (typeInfo.averageR ?? 0) + ((cost.r ?? 0) * quantity);

            if(card.type === STRIKE_TYPE) {
                //Strike specific info
                //Average force/intercept
                typeInfo.averageForce = (typeInfo.averageForce ?? 0) + ((card.force ?? 0) * quantity);
                typeInfo.averageIntercept = (typeInfo.averageIntercept ?? 0) + ((card.intercept ?? 0) * quantity);

                //Charging strikes
                if(chargingStrikeIds.includes(card.id) || conditionalChargingStrikeIds.includes(card.id)) {
                    typeInfo.chargingStrikes = (typeInfo.chargingStrikes ?? 0) + quantity;
                }
            } else if(card.type === ALLY_TYPE) {
                //Charging allies
                if(chargingAllyIds.includes(card.id) || conditionalChargingAllyIds.includes(card.id)) {
                    typeInfo.chargingAllies = (typeInfo.chargingAllies ?? 0) + quantity;
                }
            }

            return info;
        }, deckInfo);

    if (deckInfo.totalCards > 0) {
        //Average deck info
        deckInfo.averageG = (deckInfo.averageG ?? 0) / deckInfo.totalCards;
        deckInfo.averageY = (deckInfo.averageY ?? 0) / deckInfo.totalCards;
        deckInfo.averageR = (deckInfo.averageR ?? 0) / deckInfo.totalCards;

        //Average info by type
        for (const type of Object.keys(deckInfo.typeInfo)) {
            const typeInfo = deckInfo.typeInfo[type];

            if(typeInfo.totalCards > 0) {
                typeInfo.averageG = (typeInfo.averageG ?? 0) / typeInfo.totalCards;
                typeInfo.averageY = (typeInfo.averageY ?? 0) / typeInfo.totalCards;
                typeInfo.averageR = (typeInfo.averageR ?? 0) / typeInfo.totalCards;
            }
        }

        //Strike specific info
        if (deckInfo.typeInfo[STRIKE_TYPE]?.totalCards > 0) {
            const typeInfo = deckInfo.typeInfo[STRIKE_TYPE];

            //Average force/intercept
            typeInfo.averageForce = (typeInfo.averageForce ?? 0) / typeInfo.totalCards;
            typeInfo.averageIntercept = (typeInfo.averageIntercept ?? 0) / typeInfo.totalCards;
        }
    }


    //Bit inefficient, but I want to make sure every value is set
    //Average Costs
    setDeckInfoCosts("deck", deckInfo);
    setDeckInfoCosts("strikes", deckInfo?.typeInfo[STRIKE_TYPE]);
    setDeckInfoCosts("advantages", deckInfo?.typeInfo[ADVANTAGE_TYPE]);
    setDeckInfoCosts("allies", deckInfo?.typeInfo[ALLY_TYPE]);

    //Strike Information
    setDeckInfoDecimal("deck-average-force", deckInfo?.typeInfo[STRIKE_TYPE]?.averageForce ?? 0);
    setDeckInfoDecimal("deck-average-intercept", deckInfo?.typeInfo[STRIKE_TYPE]?.averageIntercept ?? 0);

    //Charging Information
    setDeckInfoValue("charging-total", (deckInfo?.typeInfo[STRIKE_TYPE]?.chargingStrikes ?? 0) + (deckInfo?.typeInfo[ALLY_TYPE]?.chargingStrikes ?? 0) + (deckInfo?.typeInfo[ADVANTAGE_TYPE]?.totalCards ?? 0));
    setDeckInfoValue("charging-strikes", deckInfo?.typeInfo[STRIKE_TYPE]?.chargingStrikes ?? 0);
    setDeckInfoValue("charging-allies", deckInfo?.typeInfo[ALLY_TYPE]?.chargingAllies ?? 0);
    setDeckInfoValue("charging-advantages", deckInfo?.typeInfo[ADVANTAGE_TYPE]?.totalCards ?? 0);
}

function setDeckInfoCosts(divPrepend, valueObject) {
    setDeckInfoDecimal(divPrepend + "-average-g", valueObject?.averageG ?? 0);
    setDeckInfoDecimal(divPrepend + "-average-y", valueObject?.averageY ?? 0);
    setDeckInfoDecimal(divPrepend + "-average-r", valueObject?.averageR ?? 0);
}

function setDeckInfoValue(divId, value) {
    const div = document.getElementById(divId);
    if(!div) {
        return;
    }

    div.textContent = value;
}

function setDeckInfoDecimal(divId, value) {
    const div = document.getElementById(divId);
    if(!div) {
        return;
    }

    div.textContent = Number(value.toFixed(2));
}

// ============================================================
// Filters
// ============================================================

const FILTER_TYPES = [STRIKE_TYPE, ADVANTAGE_TYPE, ALLY_TYPE];

let selectedTypes = new Set(FILTER_TYPES);
let selectedTraits = new Set();
let selectedSets = new Set();


function initializeCardFilters() {
    //Reset types as well
    document
            .querySelectorAll('input[name="card-type"]')
            .forEach(checkbox => {
                checkbox.checked = true;
            });

    //Traits
    selectedTraits = new Set();

    const traitContainer = document.getElementById("trait-filters");
    if (!traitContainer) {
        return;
    }

    traitContainer.innerHTML = "";

    const character = chambers[selectedChamberCharacter];
    if (!character || !Array.isArray(character.traits)) {
        return;
    }

    const traits = new Set(character.traits);
    traits.add("NONE");

    const hasZenementalCards = Object.values(cards).some(card =>
        card.trait === "ZENEMENTAL" &&
        card.character === character.character
    );

    if (hasZenementalCards) {
        traits.add("ZENEMENTAL");
    }

    [...traits]
        .sort()
        .forEach(trait => {
            selectedTraits.add(trait);

            const label = document.createElement("label");

            const checkbox = document.createElement("input");
            checkbox.type = "checkbox";
            checkbox.name = "card-trait";
            checkbox.value = trait;
            checkbox.checked = true;

            checkbox.addEventListener("change", () => {
                if (checkbox.checked) {
                    selectedTraits.add(trait);
                } else {
                    selectedTraits.delete(trait);
                }

                if (deck.chamber) {
                    applyCardFilters();
                }
            });

            label.appendChild(checkbox);
            label.appendChild(document.createTextNode(trait.charAt(0).toUpperCase() + trait.slice(1).toLowerCase()));
            traitContainer.appendChild(label);
        });

    const activeDeckContainer = document.getElementById("active-decks-filter");
    if(!activeDeckContainer) {
        return;
    }
    activeDeckContainer.innerHTML = "";

    const activeDeckLabel = document.createElement("label");
    const activeDeckCheckBox = document.createElement("input");
    activeDeckCheckBox.type = "checkbox";
    activeDeckCheckBox.name = "active-decks-filter";

    activeDeckCheckBox.addEventListener("change", () => {
        setFilterActiveDecks(activeDeckCheckBox.checked);
        if (getDeckBuilderSubview() === DECK_BUILDER_SUBVIEWS.BUILDER) {
            applyCardFilters();
        }
    });

    activeDeckLabel.appendChild(activeDeckCheckBox);
    activeDeckLabel.appendChild(document.createTextNode("Include Active Decks"));
    activeDeckContainer.appendChild(activeDeckLabel);

    const collectionContainer = document.getElementById("collection-filter");
    if(!collectionContainer) {
        return;
    }
    collectionContainer.innerHTML = "";

    const collectionLabel = document.createElement("label");
    const collectionCheckBox = document.createElement("input");
    collectionCheckBox.type = "checkbox";
    collectionCheckBox.name = "collection-filter";
    collectionCheckBox.checked = shouldFilterCollection();

    collectionCheckBox.addEventListener("change", () => {
        setFilterCollection(collectionCheckBox.checked);

        //Can't use active deck if no collection. Doesn't make sense
        if(!shouldFilterCollection()) {
            activeDeckCheckBox.checked = false;
            activeDeckCheckBox.disabled = true;
            setFilterActiveDecks(false);
        } else {
            activeDeckCheckBox.disabled = false;
        }

        if (getDeckBuilderSubview() === DECK_BUILDER_SUBVIEWS.BUILDER) {
            applyCardFilters();
        } else {
            renderChambers();
        }

        //Update card quantity
        updateCardQuantities();
    });

    collectionLabel.appendChild(collectionCheckBox);
    collectionLabel.appendChild(document.createTextNode("Use Collection"));
    collectionContainer.appendChild(collectionLabel);

    activeDeckCheckBox.disabled = !shouldFilterCollection();
    activeDeckCheckBox.checked = !activeDeckCheckBox.disabled && shouldFilterActiveDecks();
}

export function setFilterCollection(value) {
    localStorage.setItem(FILTER_COLLECTION_KEY, value);
}

export function shouldFilterCollection() {
    return localStorage.getItem(FILTER_COLLECTION_KEY) === "true";
}

function setFilterActiveDecks(value) {
    localStorage.setItem(FILTER_ACTIVE_DECKS_KEY, value);
}

function shouldFilterActiveDecks() {
    return localStorage.getItem(FILTER_ACTIVE_DECKS_KEY) === "true";
}

function updateCardQuantities() {
    Object.values(cards).forEach(card => {
        updateCardQuantity(card.id);
        updateCardQuantityInDeck(card.id);
    });
}

function initializeCardSetMap() {
    cardSetMap = {};

    Object.values(sets).forEach(set => {
        set.cardIds.forEach(cardId => {
            cardSetMap[cardId] = set.id;
        });
    });
}

function initializeChamberSetMap() {
    chamberSetMap = {};

    Object.values(sets).forEach(set => {
        set.chamberIds.forEach(chamberId => {
            chamberSetMap[chamberId] = set.id;
        });
    });
}

function initializeCardSetFilters() {
    const setContainer = document.getElementById("set-filters");

    if (!setContainer) {
        return;
    }

    setContainer.innerHTML = "";

    const savedSets = localStorage.getItem(SELECTED_SETS_KEY);
    if (savedSets) {
        try {
            selectedSets = new Set(JSON.parse(savedSets));
        } catch (error) {
            console.error("Unable to load selected sets.", error);
            selectedSets = new Set(["AME"]);
        }
    } else {
        selectedSets = new Set(["AME"]);
    }

    Object.values(sets)
        .sort((a, b) => a.name.localeCompare(b.name))
        .forEach(set => {
            const label = document.createElement("label");

            const checkbox = document.createElement("input");
            checkbox.type = "checkbox";
            checkbox.name = "card-set";
            checkbox.value = set.id;
            checkbox.checked = selectedSets.has(set.id);

            checkbox.addEventListener("change", () => {
                if (checkbox.checked) {
                    selectedSets.add(set.id);
                } else {
                    selectedSets.delete(set.id);
                }

                localStorage.setItem(
                    SELECTED_SETS_KEY,
                    JSON.stringify([...selectedSets])
                );

                if (getDeckBuilderSubview() === DECK_BUILDER_SUBVIEWS.BUILDER) {
                    applyCardFilters();
                } else {
                    renderChambers();
                }
            });

            label.appendChild(checkbox);
            label.appendChild(document.createTextNode(set.name));

            setContainer.appendChild(label);
        });
}

function isCardVisible(card) {
    if (!isCardAllowedForCharacter(card)) {
        return false;
    }

    if (!selectedTypes.has(card.type)) {
        return false;
    }

    if (!selectedTraits.has(card.trait)) {
        return false;
    }

    if (!selectedSets.has(cardSetMap[card.id])) {
        return false;
    }

    if (getMaxCopies(card.id) === 0) {
        return false;
    }

    return true;
}

function isChamberVisible(chamber) {
    return (!shouldFilterCollection() || getQuantity("chamber", chamber.id) > 0) && selectedSets.has(chamberSetMap[chamber.id]);
}


// ============================================================
// Card browser
// ============================================================

function renderCards() {
    const grid = document.getElementById("available-cards");
    const heading = document.querySelector(".available-panel h2");

    updateCardFilterVisibility();

    if (getDeckBuilderSubview() === DECK_BUILDER_SUBVIEWS.CHAMBER_SELECT) {
        heading.textContent = "Available Chambers";
        renderAvailableChambers(grid);
        return;
    }

    heading.textContent = "Available Cards";
    grid.classList.remove("chamber-grid");
    grid.innerHTML = "";

    const typeOrder = [STRIKE_TYPE, ADVANTAGE_TYPE, ALLY_TYPE];
    Object.values(cards)
        .sort((cardA, cardB) =>
            typeOrder.indexOf(cardA.type) - typeOrder.indexOf(cardB.type) ||
            cardA.name.localeCompare(cardB.name)
        )
        .forEach(card => {
            const element = createCardElement(card);
            grid.appendChild(element);
        });

    if (grid.children.length === 0) {
        grid.innerHTML = "<p>No cards available.</p>";
    }

    applyCardFilters();
}

function updateCardQuantity(cardId) {
    const cardElement = document.querySelector(`[data-card-id="${cardId}"]`);

    if (!cardElement) {
        return;
    }

    const quantity = deck.cards[cardId] || 0;
    let badge = cardElement.querySelector(".card-quantity");

    if (quantity > 0) {
        if (!badge) {
            badge = document.createElement("div");
            badge.className = "card-quantity";
            cardElement.appendChild(badge);
        }

        badge.textContent = quantity;
        badge.style.display = "flex";
    } else if (badge) {
        badge.remove();
    }

    if(quantity >= getMaxCopies(cardId)) {
        cardElement.classList.add("card-maxed");
    } else {
        cardElement.classList.remove("card-maxed");
    }
}

function getMaxCopies(cardId) {
    let maxCopies = MAX_COPIES;
    if(shouldFilterCollection()) {
        maxCopies = getQuantity("card", cardId);
    }

    if(shouldFilterActiveDecks()) {
        //Can't choose this option with collection filtering enabled
        maxCopies -= getActiveDecksCardCount(cardId, deck.id);
    }

    return Math.max(0, Math.min(maxCopies, MAX_COPIES));
}

function createCardElement(card) {
    const container = document.createElement("div");
    container.className = "card";
    container.title = card.name;
    container.dataset.cardId = card.id;

    const image = document.createElement("img");
    //image.src = `${CARD_IMAGE_PATH}${card.id}.png`;
    image.src = `${CARD_IMAGE_PATH}${card.id}.jpg`;
    image.alt = card.name;
    image.loading = "lazy";

    image.onerror = () => {
        image.alt = `${card.name} - image not found`;
    };

    container.appendChild(image);

    const quantity = deck.cards[card.id] || 0;
    if (quantity > 0) {
        const quantityElement = document.createElement("div");
        quantityElement.className = "card-quantity";
        quantityElement.textContent = quantity;

        container.appendChild(quantityElement);
    }

    if(quantity >= getMaxCopies(card.id)) {
        container.classList.add("card-maxed");
    }

    addCardMaxedPopup(container, card.id);

    container.addEventListener("click", (event) => {
        if(container.classList.contains("card-maxed")) {
            return;
        }

        event.preventDefault();
        addCardToDeck(card.id);
    });

    return container;
}

function addCardMaxedPopup(element, cardId) {
    let popup = null;
    let hovering = false;

    function showPopup() {
        if (!element.classList.contains("card-maxed")) {
                return;
        }

        const reasons = getCardMaxedReason(cardId);

        if (reasons.length === 0) {
            return;
        }

        popup = document.createElement("div");
        popup.className = "card-maxed-popup";

        reasons.forEach(reason => {
            const line = document.createElement("div");
            line.textContent = reason;
            popup.appendChild(line);
        });

        document.body.appendChild(popup);

        const rect = element.getBoundingClientRect();
        const gap = 8;

        let left = rect.left + (rect.width - popup.offsetWidth) / 2;
        let top = rect.top;

        if (top + popup.offsetHeight > window.innerHeight - gap) {
            top = window.innerHeight - popup.offsetHeight - gap;
        }

        if (top < gap) {
            top = gap;
        }

        popup.style.left = `${left}px`;
        popup.style.top = `${top}px`;
    }

    function hidePopup() {
        if (popup) {
            popup.remove();
            popup = null;
        }
    }

    element.addEventListener("mouseenter", () => {
        hovering = true;
        showPopup();
    });

    element.addEventListener("mouseleave", () => {
        hovering = false;
        hidePopup();
    });
}

function getCardMaxedReason(cardId) {
    const quantity = deck.cards[cardId] || 0;
    const reasons = [];

    // Normal maximum
    if (quantity >= MAX_COPIES) {
        reasons.push(`Maximum of ${MAX_COPIES} copies reached`);
    }

    // Collection restriction
    let collectionReasonPushed = false;
    if (shouldFilterCollection()) {
        const collectionQuantity = getQuantity("card", cardId);

        if (quantity >= collectionQuantity) {
            reasons.push(`You own ${collectionQuantity} ${collectionQuantity === 1 ? "copy" : "copies"}`);
            collectionReasonPushed = true;
        }

        // Active deck restriction
        if (shouldFilterActiveDecks()) {
            const activeDeckQuantity = getActiveDecksCardCount(cardId, deck.id);
            if (quantity >= collectionQuantity - activeDeckQuantity) {
                if(!collectionReasonPushed) {
                    reasons.push(`You own ${collectionQuantity} ${collectionQuantity === 1 ? "copy" : "copies"}`);
                }
                reasons.push(`${activeDeckQuantity} ${activeDeckQuantity === 1 ? "copy" : "copies"} already in active decks`);
            }
        }
    }

    return reasons;
}

function isCardAllowedForCharacter(card) {
    const character = chambers[selectedChamberCharacter];
    if (!character || !Array.isArray(character.traits)) {
        return false;
    }

    if (card.trait === "NONE") {
        return true;
    }

    if (card.trait === "ZENEMENTAL") {
        return card.character === character.character;
    }

    return character.traits.includes(card.trait);
}

function applyCardFilters() {
    const grid = document.getElementById("available-cards");

    Array.from(grid.children).forEach(element => {
        const cardId = element.dataset.cardId;
        const card = cards[cardId];

        element.style.display = isCardVisible(card) ? "" : "none";
    });
}

// ============================================================
// Deck manipulation
// ============================================================

function updateCardQuantityInDeck(cardId) {
    const currentQuantity = deck.cards[cardId] || -1;
    if(currentQuantity === -1) {
        return;
    }

    const max = getMaxCopies(cardId);
    if(max === 0) {
        //Remove card from deck
        delete deck.cards[cardId];
    } else {
        deck.cards[cardId] = Math.min(currentQuantity, max);
    }

    renderDeck();
    updateCardQuantity(cardId);
    saveDeckToStorage();
    updateDeckInformation();
}

function addCardToDeck(cardId) {
    const card = cards[cardId];
    if (!card || !isCardAllowedForCharacter(card)) {
        return;
    }

    const currentQuantity = deck.cards[cardId] || 0;

    if (currentQuantity >= getMaxCopies(cardId)) {
        deck.cards[cardId] = getMaxCopies(cardId);
    } else {
        deck.cards[cardId] = currentQuantity + 1;
    }

    renderDeck();
    updateCardQuantity(cardId);
    saveDeckToStorage();
    updateDeckInformation();
}


function removeCardFromDeck(cardId) {
    const currentQuantity = deck.cards[cardId] || 0;

    if (currentQuantity <= 1) {
        delete deck.cards[cardId];
    } else {
        deck.cards[cardId] = currentQuantity - 1;
    }

    renderDeck();
    updateCardQuantity(cardId);
    saveDeckToStorage();
    updateDeckInformation();
}


// ============================================================
// Deck rendering
// ============================================================

function renderDeck() {
    renderDeckCardCount();
    renderDeckCardList();
    renderSelectedChamber();
}


function getDeckSize() {
    return Object.values(deck.cards)
        .reduce((total, quantity) => total + quantity, 0);
}


function renderDeckCardCount() {
    const count = getDeckSize();
    document.getElementById("deck-header-card-count").textContent = `${count} / 60`;
}

function renderDeckCardList() {
    const element = document.getElementById("deck-cards");
    element.innerHTML = "";

    const cardIds = Object.keys(deck.cards);

    if (cardIds.length === 0) {
        element.innerHTML = "<p>Your deck is empty.</p>";
        return;
    }

    const typeOrder = [
        [STRIKE_TYPE, "Strikes"],
        [ADVANTAGE_TYPE, "Advantages"],
        [ALLY_TYPE, "Allies"]
    ];

    typeOrder.forEach(([type, label]) => {
        const typeCardIds = cardIds.filter(cardId =>
            cards[cardId] && cards[cardId].type === type
        );

        const section = document.createElement("section");
        section.className = "deck-type-section";

        if (type === STRIKE_TYPE) {
            section.classList.add("strike-section");
        }

        const header = document.createElement("div");
        header.className = "deck-type-header";
        header.setAttribute("role", "button");
        header.setAttribute("tabindex", "0");
        header.setAttribute("aria-expanded", deckSectionOpen[type]);

        const arrow = document.createElement("span");
        arrow.className = "deck-type-arrow";
        arrow.textContent = deckSectionOpen[type] ? "▾" : "▸";

        const title = document.createElement("h3");
        const count = typeCardIds.reduce(
            (total, cardId) => total + deck.cards[cardId],
            0
        );
        title.textContent = `${label} — ${count}`;

        header.appendChild(arrow);
        header.appendChild(title);

        const toggleSection = () => {
            deckSectionOpen[type] = !deckSectionOpen[type];
            renderDeckCardList();
        };

        header.addEventListener("click", toggleSection);
        header.addEventListener("keydown", event => {
            if (event.key === "Enter" || event.key === " ") {
                event.preventDefault();
                toggleSection();
            }
        });

        section.appendChild(header);

        if (deckSectionOpen[type]) {
            const sortHeader = document.createElement("div");
            sortHeader.className = "deck-sort-header";

            const sortColumns = [
                ["qty", "Qty"],
                ["trait", "Trait"],
                ["name", "Name"],
                ["cost", "Cost"]
            ];

            if (type === STRIKE_TYPE) {
                sortColumns.push(
                    ["intercept", "Intercept"],
                    ["force", "Force"]
                );
            }

            sortColumns.forEach(([sort, label]) => {
                const button = document.createElement("button");
                button.type = "button";
                button.className = "deck-sort-button";
                button.dataset.sort = sort;
                button.textContent = label;

                button.addEventListener("click", event => {
                    event.stopPropagation();

                    const state = deckSortState[type];

                    if (state.sort === sort) {
                        state.ascending = !state.ascending;
                    } else {
                        state.sort = sort;
                        state.ascending = true;
                    }

                    renderDeckCardList();
                });

                sortHeader.appendChild(button);
            });

            section.appendChild(sortHeader);

            const cardList = [...typeCardIds];

            const sortState = deckSortState[type];
            const deckSort = sortState.sort;
            const deckSortAscending = sortState.ascending;

            if (deckSort) {
                cardList.sort((cardIdA, cardIdB) => {
                    const cardA = cards[cardIdA];
                    const cardB = cards[cardIdB];
                    let result;

                    if (deckSort === "qty") {
                        result =
                            deck.cards[cardIdA] - deck.cards[cardIdB] ||
                            cardA.name.localeCompare(cardB.name);

                    } else if (deckSort === "cost") {
                        const costA = cardA.cost || {};
                        const costB = cardB.cost || {};

                        const sortCost = value => value === 0 ? Infinity : value;

                        result =
                            sortCost(costA.g || 0) - sortCost(costB.g || 0) ||
                            sortCost(costA.y || 0) - sortCost(costB.y || 0) ||
                            sortCost(costA.r || 0) - sortCost(costB.r || 0) ||
                            cardA.name.localeCompare(cardB.name);

                    } else if (deckSort === "trait") {
                        const traitA = cardA.trait || "NONE";
                        const traitB = cardB.trait || "NONE";

                        if (traitA === "NONE" && traitB !== "NONE") {
                            result = -1;
                        } else if (traitA !== "NONE" && traitB === "NONE") {
                            result = 1;
                        } else {
                            result =
                                traitA.localeCompare(traitB) ||
                                cardA.name.localeCompare(cardB.name);
                        }

                    } else if (deckSort === "intercept") {
                        result =
                            (cardA.intercept || 0) -
                            (cardB.intercept || 0) ||
                            cardA.name.localeCompare(cardB.name);

                    } else if (deckSort === "force") {
                        result =
                            (cardA.force || 0) -
                            (cardB.force || 0) ||
                            cardA.name.localeCompare(cardB.name);

                    } else {
                        result = cardA.name.localeCompare(cardB.name);
                    }

                    return deckSortAscending ? result : -result;
                });
            }

            cardList.forEach(cardId => {
                const card = cards[cardId];

                const row = document.createElement("div");
                row.className = "deck-card";

                const controls = document.createElement("div");
                controls.className = "quantity-controls";

                const removeButton = document.createElement("button");
                removeButton.type = "button";

                if (deck.cards[cardId] === 1) {
                    removeButton.innerHTML = `
                        <svg viewBox="0 0 24 24" aria-hidden="true">
                            <path d="M5 7h14M10 4h4l1 3H9l1-3zM7 7l1 13h8l1-13M10 10v7M14 10v7"/>
                        </svg>
                    `;
                } else {
                    removeButton.textContent = "−";
                }

                removeButton.addEventListener(
                    "click",
                    () => removeCardFromDeck(cardId)
                );

                const quantity = document.createElement("span");
                quantity.textContent = deck.cards[cardId];

                const addButton = document.createElement("button");
                addButton.textContent = "+";
                addButton.type = "button";
                addButton.disabled = deck.cards[cardId] >= getMaxCopies(cardId);

                addButton.addEventListener(
                    "click",
                    () => addCardToDeck(cardId)
                );

                controls.appendChild(removeButton);
                controls.appendChild(quantity);
                controls.appendChild(addButton);

                const trait = document.createElement("div");
                trait.className = "deck-card-trait";

                if (
                    card.trait &&
                    card.trait !== "NONE"
                ) {
                    const traitIcon = document.createElement("img");
                    traitIcon.src = `${TRAIT_ICON_PATH}${card.trait}.png`;
                    traitIcon.alt = card.trait;
                    trait.appendChild(traitIcon);
                }

                const name = document.createElement("div");
                name.className = "deck-card-name";
                name.textContent = card.name;

                addCardHoverPreview(
                    name,
                    //`${CARD_IMAGE_PATH}${card.id}.png`
                    `${CARD_IMAGE_PATH}${card.id}.jpg`
                );

                const cost = document.createElement("div");
                cost.className = "deck-card-cost";

                const costComponents = [
                    ["g", "green"],
                    ["y", "yellow"],
                    ["r", "red"]
                ];

                costComponents.forEach(([component, color]) => {
                    if (
                        card.cost &&
                        Object.prototype.hasOwnProperty.call(
                            card.cost,
                            component
                        )
                    ) {
                        const circle = document.createElement("span");
                        circle.className = `deck-cost-circle deck-cost-${color}`;
                        circle.textContent = card.cost[component];
                        cost.appendChild(circle);
                    }
                });

                row.appendChild(controls);
                row.appendChild(trait);
                row.appendChild(name);
                row.appendChild(cost);

                if (type === STRIKE_TYPE) {
                    const intercept = document.createElement("div");
                    intercept.className = "deck-card-intercept";
                    intercept.textContent = card.intercept ?? "";

                    const force = document.createElement("div");
                    force.className = "deck-card-force";
                    force.textContent = card.force ?? "";

                    row.appendChild(intercept);
                    row.appendChild(force);
                }

                section.appendChild(row);
            });
        }

        element.appendChild(section);
    });

    updateDeckNameColumnWidth();
}

function updateDeckNameColumnWidth() {
    const sections = document.querySelectorAll(".deck-type-section");

    if (sections.length === 0) {
        return;
    }

    let maxNameWidth = 0;

    sections.forEach(section => {
        const nameElements = section.querySelectorAll(".deck-card-name");

        nameElements.forEach(nameElement => {
            maxNameWidth = Math.max(
                maxNameWidth,
                nameElement.scrollWidth
            );
        });
    });

    document.documentElement.style.setProperty(
        "--deck-name-width",
        `${maxNameWidth}px`
    );
}

//function updateDeckNameColumnWidth() {
//    const sections = document.querySelectorAll(".deck-type-section");
//
//    if (sections.length === 0) {
//        return;
//    }
//
//    let maxNameWidth = 0;
//
//    sections.forEach(section => {
//        const nameElements = section.querySelectorAll(".deck-card-name");
//
//        nameElements.forEach(nameElement => {
//            const measure = document.createElement("span");
//            measure.textContent = nameElement.textContent;
//            measure.style.cssText = `
//                position: absolute;
//                visibility: hidden;
//                white-space: nowrap;
//                font: ${getComputedStyle(nameElement).font};
//            `;
//
//            document.body.appendChild(measure);
//            maxNameWidth = Math.max(maxNameWidth, measure.offsetWidth);
//            measure.remove();
//        });
//    });
//
//    document.documentElement.style.setProperty(
//        "--deck-name-width",
//        `${maxNameWidth}px`
//    );
//}

// ============================================================
// Chambers
// ============================================================

function renderChambers() {
    renderSelectedChamber();

    const heading = document.querySelector(".available-panel h2");
    const grid = document.getElementById("available-cards");

    updateCardFilterVisibility();

    if (getDeckBuilderSubview() === DECK_BUILDER_SUBVIEWS.CHAMBER_SELECT) {
        heading.textContent = "Available Chambers";
        renderAvailableChambers(grid);
    } else {
        heading.textContent = "Available Cards";
        renderCards();
    }
}

function renderAvailableChambers(element) {
    element.innerHTML = "";
    element.classList.add("chamber-grid");

    const character = chambers[selectedChamberCharacter];
    if (!character || !character.chambers) {
        element.innerHTML = "<p>No chambers available.</p>";
        return;
    }

    Object.entries(character.chambers)
        .filter(([chamberId, chamber]) => isChamberVisible(chamber))
        .sort(([a], [b]) => a.localeCompare(b))
        .forEach(([chamberId, chamber]) => {
            element.appendChild(
                createChamberChoice(
                    selectedChamberCharacter,
                    chamberId,
                    chamber
                )
            );
        });
}

function createChamberPreview(characterKey, chamberId, side = "front") {
    const chamber = chambers[characterKey].chambers[chamberId];
    const container = document.createElement("div");
    container.className = "mini-chamber";

    const top = document.createElement("img");
    const bottom = document.createElement("img");

    if (side === "front") {
        top.src = `${CHAMBER_IMAGE_PATH}${characterKey}/${chamber.front}.png`;
        bottom.src = `${CHAMBER_IMAGE_PATH}${characterKey}/Front.png`;
    } else {
        top.src = `${CHAMBER_IMAGE_PATH}${characterKey}/${chamber.back}.png`;
        bottom.src = `${CHAMBER_IMAGE_PATH}${characterKey}/Back.png`;
    }

    top.alt = chamber[side];
    bottom.alt = side === "front" ? characterKey : `${characterKey} back`;

    container.appendChild(top);
    container.appendChild(bottom);
    return container;
}

function selectChamber(chamberId) {
    deck.chamber = {
        id: chamberId,
        character: selectedChamberCharacter
    };

    setDeckBuilderSubview(DECK_BUILDER_SUBVIEWS.BUILDER);
    saveDeckToStorage();

    renderSelectedChamber();
    renderCards();
}

function renderSelectedChamber() {
    const element = document.getElementById("selected-chamber");
    element.innerHTML = "";

    const character = chambers[selectedChamberCharacter];
    if (!character) {
        return;
    }

    const deckNameContainer = document.createElement("div");
    deckNameContainer.className = "deck-name-container";

    const deckNameLabel = document.createElement("span");
    deckNameLabel.id = "deck-name-label";
    deckNameLabel.className = "deck-name-label";
    deckNameLabel.textContent = deck.name || character.name;

    const editButton = document.createElement("img");
    editButton.type = "button";
    editButton.className = "deck-name-edit-icon";
    editButton.setAttribute("aria-label", "Edit deck name");
    editButton.title = "Edit deck name";
    editButton.src = "images/icons/edit name.png";

    editButton.addEventListener("click", () => {
        beginEditingDeckName(deckNameContainer, deckNameLabel, editButton);
    });

    deckNameContainer.appendChild(deckNameLabel);
    deckNameContainer.appendChild(editButton);
    element.appendChild(deckNameContainer);

    const preview = document.createElement("div");
    preview.className = "chamber-preview";

    preview.appendChild(createClickableChamberImage(
        `${CHAMBER_IMAGE_PATH}${selectedChamberCharacter}/Front.png`,
        character.name
    ));

    if (deck.chamber) {
        const chamberCard = character.chambers[deck.chamber.id];
        if (chamberCard) {
            preview.appendChild(createClickableChamberImage(
                `${CHAMBER_IMAGE_PATH}${selectedChamberCharacter}/${chamberCard.front}.png`,
                chamberCard.front
            ));

            preview.appendChild(createClickableChamberImage(
                `${CHAMBER_IMAGE_PATH}${selectedChamberCharacter}/${chamberCard.back}.png`,
                chamberCard.back
            ));
        }
    }

    element.appendChild(preview);
}

function beginEditingDeckName(container, label, editButton) {
    if (container.querySelector("input")) {
        return;
    }

    const originalName = deck.name;
    const input = document.createElement("input");

    input.type = "text";
    input.className = "deck-name-input";
    input.value = originalName;
    input.setAttribute("aria-label", "Deck name");

    let cancelled = false;

    const finishEditing = () => {
        if (!container.contains(input)) {
            return;
        }

        const value = input.value.trim();

        if (!cancelled && value) {
            deck.name = value;
            label.textContent = deck.name;
            saveDeckToStorage();
        } else {
            deck.name = originalName;
            label.textContent = originalName;
        }

        input.replaceWith(label);
        editButton.style.display = "";
    };

    input.addEventListener("keydown", event => {
        if (event.key === "Enter") {
            event.preventDefault();
            input.blur();
        } else if (event.key === "Escape") {
            event.preventDefault();
            cancelled = true;
            input.blur();
        }
    });

    input.addEventListener("blur", finishEditing);

    label.replaceWith(input);
    editButton.style.display = "none";

    input.focus();
    input.select();
}

function createClickableChamberImage(src, alt) {
    const container = document.createElement("div");
    container.classList.add("chamber-side");

    const image = document.createElement("img");
    image.src = src;
    image.alt = alt;
    image.classList.add("clickable");
    image.classList.add("chamber-image");

    image.addEventListener("click", showAvailableChambers);

    container.appendChild(image);
    return container;
}

function showAvailableChambers() {
    const heading = document.querySelector(".available-panel h2");
    const grid = document.getElementById("available-cards");
    grid.classList.add("chamber-grid");

    setDeckBuilderSubview(DECK_BUILDER_SUBVIEWS.CHAMBER_SELECT);
    updateCardFilterVisibility();

    heading.textContent = "Available Chambers";
    grid.innerHTML = "";

    const character = chambers[selectedChamberCharacter];

    if (!character || !character.chambers) {
        grid.innerHTML = "<p>No chambers available.</p>";
        return;
    }

    Object.entries(character.chambers)
        .filter(([chamberId, chamber]) => isChamberVisible(chamber))
        .sort(([a], [b]) => a.localeCompare(b))
        .forEach(([id, chamber]) => {
            const element = createChamberChoice(
                selectedChamberCharacter,
                id,
                chamber
            );

        grid.appendChild(element);
    });
}

function createChamberChoice(characterKey, id, chamber) {
    const element = document.createElement("div");
    element.className = "chamber-choice";

    if (deck.chamber?.id === id) {
        element.classList.add("selected");
    }

    const front = document.createElement("img");
    front.src = `${CHAMBER_IMAGE_PATH}${characterKey}/${chamber.front}.png`;

    const back = document.createElement("img");
    back.src = `${CHAMBER_IMAGE_PATH}${characterKey}/${chamber.back}.png`;

    const label = document.createElement("div");
    label.textContent = id;

    element.appendChild(front);
    element.appendChild(back);
    element.appendChild(label);

    element.addEventListener("click", () => {
        selectChamber(id);
    });

    return element;
}

// ============================================================
// Local storage
// ============================================================

function saveDeckToStorage() {
    localStorage.setItem(
        STORAGE_KEY,
        JSON.stringify(deck)
    );
}

function loadSavedDeckFromStorage() {
    const saved = localStorage.getItem(STORAGE_KEY);
    if (!saved) {
        return;
    }

    try {
        const parsed = JSON.parse(saved);

        if (parsed &&
            typeof parsed === "object" &&
            parsed.cards &&
            typeof parsed.cards === "object"
        ) {
            deck = {
                id: parsed.id,
                name: typeof parsed.name === "string"
                    ? parsed.name
                    : "",
                chamber:
                    parsed.chamber &&
                    parsed.chamber.character &&
                    parsed.chamber.id
                        ? parsed.chamber
                        : null,
                cards: parsed.cards
            };
        }
    } catch (error) {
        console.error("Unable to load saved deck.", error);
    }
}


export async function saveDeck() {
    saveDeckToStorage();

    const saved = await saveDeckToDatabase();

    if (saved) {
        showNotification("Deck saved.", "success");
    } else {
        showNotification("Unable to save deck.", "error");
    }
}

export async function openSavedDeck(savedDeck) {
    if (!savedDeck || !savedDeck.character) {
        return false;
    }

    return await navigateToDeckBuilder(
        savedDeck.character,
        savedDeck
    );
}

async function saveDeckToDatabase() {
    const {
        data: { user },
        error: userError
    } = await supabase.auth.getUser();

    if (userError) {
        console.error("Unable to get authenticated user:", userError);
        return false;
    }

    if (!user) {
        console.warn("Cannot save deck: no authenticated user.");
        return false;
    }

    const deckData = {
        user_id: user.id,
        name: deck.name,
        character: deck.chamber?.character || selectedChamberCharacter || null,
        chamber: deck.chamber?.id || null,
        cards: deck.cards,
    };

    let result;

    if (deck.id) {
        result = await supabase
            .from("decks")
            .update(deckData)
            .eq("id", deck.id)
            .select()
            .single();
    } else {
        result = await supabase
            .from("decks")
            .insert(deckData)
            .select()
            .single();
    }

    if (result.error) {
        console.error("Unable to save deck:", result.error);
        return false;
    }

    deck.id = result.data.id;

    document.dispatchEvent(new CustomEvent("deckssaved"));

    return true;
}


function clearDeck() {
    if (!confirm("Are you sure you want to clear the deck?")) {
        return;
    }

    deck = {
        id: null,
        name: deck.name,
        chamber: null,
        cards: {}
    };

    saveDeckToStorage();

    renderChambers();
    renderDeck();
}

function addCardHoverPreview(element, imageSrc) {
    let hoverTimer = null;
    let preview = null;
    let hovering = false;

    function hidePreview() {
        if (hoverTimer) {
            clearTimeout(hoverTimer);
            hoverTimer = null;
        }

        if (preview) {
            preview.remove();
            preview = null;
        }
    }

    function positionPreview() {
        if (!preview || !hovering) {
            return;
        }

        const gap = 10;
        const rect = element.getBoundingClientRect();

        let left = rect.right + gap;

        if (left + preview.offsetWidth > window.innerWidth - gap) {
            left = rect.left - preview.offsetWidth - gap;
        }

        let top = rect.top +
            (rect.height - preview.offsetHeight) / 2;

        if (top + preview.offsetHeight > window.innerHeight - gap) {
            top = window.innerHeight - preview.offsetHeight - gap;
        }

        if (top < gap) {
            top = gap;
        }

        preview.style.left = `${left}px`;
        preview.style.top = `${top}px`;
        preview.style.visibility = "visible";
    }

    function showPreview() {
        if (!hovering || preview) {
            return;
        }

        preview = document.createElement("img");
        preview.src = imageSrc;
        preview.className = "card-hover-preview";

        // Keep the preview invisible until its dimensions are known
        // and its position has been calculated.
        preview.style.visibility = "hidden";

        preview.addEventListener("load", () => {
            positionPreview();
        });

        document.body.appendChild(preview);

        // Handles the case where the image is already cached.
        if (preview.complete) {
            positionPreview();
        }
    }

    function startTimer() {
        clearTimeout(hoverTimer);

        hoverTimer = setTimeout(() => {
            hoverTimer = null;
            showPreview();
        }, 50);
    }

    element.addEventListener("mouseenter", () => {
        hovering = true;
        startTimer();
    });

    element.addEventListener("mousemove", () => {
        if (!hovering || preview) {
            return;
        }

        startTimer();
    });

    element.addEventListener("mouseleave", () => {
        hovering = false;
        hidePreview();
    });
}

function updateCardFilterVisibility() {
    const typeFilterGroup = document.getElementById("type-filter-group");
    if (typeFilterGroup) {
        typeFilterGroup.hidden = (getDeckBuilderSubview() !== DECK_BUILDER_SUBVIEWS.BUILDER);
    }

    const traitFilterGroup = document.getElementById("trait-filter-group");
    if (traitFilterGroup) {
        traitFilterGroup.hidden = (getDeckBuilderSubview() !== DECK_BUILDER_SUBVIEWS.BUILDER);
    }

    //The goal with these next two logic blocks is to uncheck the boxes when the user logs out
    const activeDecksFilter = document.getElementById("active-decks-filter");
    if(activeDecksFilter) {
        const wasHidden = activeDecksFilter.hidden;
        const noUser = !getAppUser();

        activeDecksFilter.hidden = noUser || (getDeckBuilderSubview() !== DECK_BUILDER_SUBVIEWS.BUILDER);
        if(noUser && activeDecksFilter.hidden && wasHidden !== activeDecksFilter.hidden) {
            const checkbox = activeDecksFilter.querySelector('input[name="active-decks-filter"]');
            checkbox.checked = false;
            checkbox.dispatchEvent(new Event('change'));
        }
    }

    const collectionFilter = document.getElementById("collection-filter");
    if(collectionFilter) {
        const wasHidden = collectionFilter.hidden;
        collectionFilter.hidden = !getAppUser();
        if(collectionFilter.hidden && wasHidden !== collectionFilter.hidden) {
            const checkbox = collectionFilter.querySelector('input[name="collection-filter"]');
            checkbox.checked = false;
            checkbox.dispatchEvent(new Event('change'));
        }
    }
}