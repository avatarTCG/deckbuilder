import { supabase } from "./supabase.js";
import { getAppUser, SCREENS } from "./app.js";
import { getCards, getChambers, getSets } from "./commondata.js";

const CARD_IMAGE_PATH = "images/cards/";
const CHAMBER_IMAGE_PATH = "images/chambers/";
const FILTER_STORAGE_KEY = "card-collection-filters";

const state = {
    subview: "cards",
    ownership: "all",
    selectedSets: null,
    types: new Set(["STRIKE", "ADVANTAGE", "ALLY"]),
    traits: null,
    cards: {},
    chambers: {},
    chamberList: [],
    sets: {},
    cardSetMap: {},
    chamberSetMap: {},
    quantities: new Map(),
    initialized: false,
    loading: false
};

let page;
let grid;
let summary;
let typeFilterGroup;
let traitFilterGroup;
let typeFilters;
let traitFilters;
let setFilters;
let ownershipButtons;
let subviewButtons;
const pendingUpdates = new Map();

let collectionReady = Promise.resolve();

// ============================================================
// Initialization
// ============================================================

document.addEventListener("DOMContentLoaded", initialize);
document.addEventListener("screenchange", event => {
    if (event.detail.screen === SCREENS.CARD_COLLECTION) {
        //loadCollection();
    }
});

async function initialize() {
    page = document.querySelector(".card-collection-page");
    if (!page) {
        return;
    }

    renderShell();
    restoreFilterState();
    setupFilterListeners();
    state.initialized = true;

    if (getAppUser()) {
        collectionReady = loadCollection();
        await collectionReady;
    }
}

export function waitForCollection() {
    return collectionReady;
}

function renderShell() {
    grid = page.querySelector("#card-collection-grid");
    summary = page.querySelector("#card-collection-summary");
    typeFilterGroup = page.querySelector("#collection-type-filter-group");
    traitFilterGroup = page.querySelector("#collection-trait-filter-group");
    typeFilters = page.querySelector("#collection-type-filters");
    traitFilters = page.querySelector("#collection-trait-filters");
    setFilters = page.querySelector("#collection-set-filters");
    ownershipButtons = [...page.querySelectorAll("[data-ownership-filter]")];
    subviewButtons = [...page.querySelectorAll("[data-collection-view]")];
}

async function loadCollection() {
    if (!state.initialized || state.loading) {
        return;
    }

    const user = getAppUser();
    if (!user) {
        renderLoggedOut();
        return;
    }

    state.loading = true;
    grid.innerHTML = "<p>Loading collection...</p>";

    try {
        [state.cards, state.chambers, state.sets] = await Promise.all([
            getCards(),
            getChambers(),
            getSets()
        ]);

        initializeSetMaps();
        initializeChambers();
        initializeTraitFilters();
        initializeSetFilters();
        await loadOwnedQuantities(user.id);
        render();
    } catch (error) {
        console.error("Unable to load card collection:", error);
        grid.innerHTML = "<p>Unable to load card collection.</p>";
    } finally {
        state.loading = false;
    }
}

function renderLoggedOut() {
    summary.textContent = "";
    grid.innerHTML = "<p>Log in to view and manage your collection.</p>";
}

// ============================================================
// Filters
// ============================================================

function restoreFilterState() {
    try {
        const saved = JSON.parse(localStorage.getItem(FILTER_STORAGE_KEY) || "null");
        if (!saved) {
            return;
        }

        if (["all", "owned", "unowned"].includes(saved.ownership)) {
            state.ownership = saved.ownership;
        }

        if (typeof saved.set === "string") {
            state.set = saved.set;
        }

        if (Array.isArray(saved.types) && saved.types.length) {
            state.types = new Set(saved.types);
        }

        if (Array.isArray(saved.traits) && saved.traits.length) {
            state.traits = new Set(saved.traits);
        }
    } catch (error) {
        console.error("Unable to restore collection filters:", error);
    }
}

function saveFilterState() {
    localStorage.setItem(FILTER_STORAGE_KEY, JSON.stringify({
        ownership: state.ownership,
        sets: [...state.selectedSets],
        types: [...state.types],
        traits: [...state.traits]
    }));
}

function setupFilterListeners() {
    ownershipButtons.forEach(button => {
        button.addEventListener("click", () => {
            state.ownership = button.dataset.ownershipFilter;
            updateFilterUI();
            saveFilterState();
            applyFilters();
        });
    });

    subviewButtons.forEach(button => {
        button.addEventListener("click", () => {
            state.subview = button.dataset.collectionView;
            updateFilterUI();
            render();
        });
    });
}

function initializeSetFilters() {
    const sets = Object.values(state.sets)
            .map(({ id, name }) => ({ id, name }))
            .sort((a, b) => a.name.localeCompare(b.name));
    const setIds = new Set(Object.values(sets)
            .map(set => set.id)
            .sort((a, b) => a.localeCompare(b)));

    setFilters.replaceChildren();

    if (!state.selectedSets) {
        state.selectedSets = new Set(setIds);
    } else {
        state.selectedSets = new Set(
            [...state.selectedSets].filter(set => setIds.has(set))
        );

        if (!state.selectedSets.size) {
            state.selectedSets = new Set(setIds);
        }
    }

    [...sets]
        .sort()
        .forEach(set => {
            const label = document.createElement("label");
            const checkbox = document.createElement("input");

            checkbox.type = "checkbox";
            checkbox.value = set.id;
            checkbox.checked = state.selectedSets.has(set.id);

            checkbox.addEventListener("change", () => {
                if (checkbox.checked) {
                    state.selectedSets.add(set.id);
                } else {
                    state.selectedSets.delete(set.id);
                }

                saveFilterState();
                applyFilters();
            });

            label.append(
                checkbox,
                document.createTextNode(formatLabel(set.name))
            );
            setFilters.appendChild(label);
        });
}

function initializeTraitFilters() {
    const traits = new Set(
        Object.values(state.cards)
            .map(card => card.trait)
            .filter(Boolean)
    );

    traitFilters.replaceChildren();

    if (!state.traits) {
        state.traits = new Set(traits);
    } else {
        state.traits = new Set(
            [...state.traits].filter(trait => traits.has(trait))
        );

        if (!state.traits.size) {
            state.traits = new Set(traits);
        }
    }

    [...traits]
        .sort()
        .forEach(trait => {
            const label = document.createElement("label");
            const checkbox = document.createElement("input");

            checkbox.type = "checkbox";
            checkbox.value = trait;
            checkbox.checked = state.traits.has(trait);

            checkbox.addEventListener("change", () => {
                if (checkbox.checked) {
                    state.traits.add(trait);
                } else {
                    state.traits.delete(trait);
                }

                saveFilterState();
                applyFilters();
            });

            label.append(
                checkbox,
                document.createTextNode(formatLabel(trait))
            );
            traitFilters.appendChild(label);
        });
}

function initializeTypeFilters() {
    typeFilters.replaceChildren();

    ["STRIKE", "ADVANTAGE", "ALLY"].forEach(type => {
        const label = document.createElement("label");
        const checkbox = document.createElement("input");

        checkbox.type = "checkbox";
        checkbox.value = type;
        checkbox.checked = state.types.has(type);

        checkbox.addEventListener("change", () => {
            if (checkbox.checked) {
                state.types.add(type);
            } else {
                state.types.delete(type);
            }

            saveFilterState();
            applyFilters();
        });

        label.append(
            checkbox,
            document.createTextNode(formatLabel(type))
        );
        typeFilters.appendChild(label);
    });
}

function updateFilterUI() {
    ownershipButtons.forEach(button => {
        const selected = button.dataset.ownershipFilter === state.ownership;
        button.classList.toggle("selected", selected);
        button.setAttribute("aria-pressed", String(selected));
    });

    subviewButtons.forEach(button => {
        const selected = button.dataset.collectionView === state.subview;
        button.classList.toggle("selected", selected);
        button.setAttribute("aria-selected", String(selected));
    });
    const cards = state.subview === "cards";
    typeFilterGroup.classList.toggle("hidden", !cards);
    traitFilterGroup.classList.toggle("hidden", !cards);
}

function applyFilters() {
    updateFilterUI();

    const items = state.subview === "cards"
        ? Object.values(state.cards)
        : state.chamberList;

    items.forEach(item => {
        const element = grid.querySelector(`[data-item-id="${CSS.escape(item.id)}"]`);
        if (!element) {
            return;
        }

        element.hidden = !isVisible(item, state.subview);
    });

    updateSummary();
    updateEmptyMessage();
}

function isVisible(item, type) {
    const itemType = type === "cards" ? "card" : "chamber";
    const quantity = getQuantity(itemType, item.id);

    if (state.ownership === "owned" && quantity <= 0) {
        return false;
    }

    if (state.ownership === "unowned" && quantity > 0) {
        return false;
    }

    if (type === "cards") {
        if (!state.selectedSets.has(state.cardSetMap[item.id])) {
            return false;
        }

        if (!state.types.has(item.type)) {
            return false;
        }

        if (!state.traits.has(item.trait)) {
            return false;
        }
    } else if(type === "chambers") {
        return state.selectedSets.has(state.chamberSetMap[item.id]);
    }

    return true;
}

// ============================================================
// Rendering
// ============================================================

function render() {
    updateFilterUI();
    initializeTypeFilters();
    grid.replaceChildren();

    if (state.subview === "cards") {
        renderCards();
    } else {
        renderChambers();
    }

    applyFilters();

    updateSummary();
    updateEmptyMessage();
}

function renderCards() {
    const typeOrder = ["STRIKE", "ADVANTAGE", "ALLY"];

    Object.values(state.cards)
        .sort((a, b) =>
            typeOrder.indexOf(a.type) - typeOrder.indexOf(b.type) ||
            a.name.localeCompare(b.name)
        )
        .forEach(card => grid.appendChild(createCardElement(card)));
}

function renderChambers() {
    state.chamberList
        .slice()
        .sort((a, b) => a.id.localeCompare(b.id))
        .forEach(chamber => grid.appendChild(createChamberElement(chamber)));
}

function createCardElement(card) {
    const element = document.createElement("article");
    element.className = "card-collection-item";
    element.dataset.itemId = card.id;
    element.dataset.itemType = "card";

    const image = document.createElement("img");
    //image.src = `${CARD_IMAGE_PATH}${card.id}.png`;
    image.src = `${CARD_IMAGE_PATH}${card.id}.jpg`;
    image.alt = card.name;
    image.loading = "lazy";

    const controls = createQuantityControls("card", card.id);

    element.append(image, controls);
    return element;
}

function createChamberElement(chamber) {
    const element = document.createElement("article");
    element.className = "card-collection-item chamber-collection-item";
    element.dataset.itemId = chamber.id;
    element.dataset.itemType = "chamber";

    const front = document.createElement("img");
    front.src = `${CHAMBER_IMAGE_PATH}${chamber.character}/${chamber.data.front}.png`;
    front.alt = chamber.data.front || chamber.id;
    front.loading = "lazy";

    const back = document.createElement("img");
    back.src = `${CHAMBER_IMAGE_PATH}${chamber.character}/${chamber.data.back}.png`;
    back.alt = chamber.data.back || `${chamber.id} back`;
    back.loading = "lazy";

    const label = document.createElement("div");
    label.className = "card-collection-item-label";
    label.textContent = chamber.id;

    const controls = createQuantityControls("chamber", chamber.id);

    element.append(front, back, label, controls);
    return element;
}

function createQuantityControls(type, id) {
    const controls = document.createElement("div");
    controls.className = "card-collection-quantity-controls";

    const decrease = document.createElement("button");
    decrease.type = "button";
    decrease.textContent = "−";
    decrease.title = "Decrease quantity";
    decrease.setAttribute("aria-label", `Decrease ${id}`);
    decrease.disabled = getQuantity(type, id) <= 0;
    decrease.tabIndex = -1;

    const input = document.createElement("input");
    input.type = "number";
    input.min = "0";
    input.step = "1";
    input.value = getQuantity(type, id);
    input.setAttribute("aria-label", `Quantity owned for ${id}`);
    input.addEventListener("focus", () => input.select());

    const increase = document.createElement("button");
    increase.type = "button";
    increase.textContent = "+";
    increase.title = "Increase quantity";
    increase.setAttribute("aria-label", `Increase ${id}`);
    increase.tabIndex = -1;

    decrease.addEventListener("click", () => {
        setQuantity(type, id, getQuantity(type, id) - 1);
    });

    increase.addEventListener("click", () => {
        setQuantity(type, id, getQuantity(type, id) + 1);
    });

    const commitInput = () => {
        const value = Number.parseInt(input.value, 10);
        setQuantity(type, id, Number.isFinite(value) ? Math.max(0, value) : getQuantity(type, id));
    };

    input.addEventListener("change", commitInput);
    input.addEventListener("keydown", event => {
        if (event.key === "Enter") {
            event.preventDefault();
            input.blur();
        }
    });

    controls.append(decrease, input, increase);
    return controls;
}

function updateItemQuantity(type, id) {
    const element = grid.querySelector(`[data-item-id="${CSS.escape(id)}"]`);
    if (!element) {
        return;
    }

    const quantityInput = element.querySelector(".card-collection-quantity-controls input");
    const decrease = element.querySelector(".card-collection-quantity-controls button:first-child");

    if (quantityInput) {
        quantityInput.value = getQuantity(type, id);
    }

    if (decrease) {
        decrease.disabled = getQuantity(type, id) <= 0;
    }
}

// ============================================================
// Collection persistence
// ============================================================

async function loadOwnedQuantities(userId) {
    const { data, error } = await supabase
        .from("collections")
        .select("item_type, item_id, quantity")
        .eq("user_id", userId);

    if (error) {
        throw error;
    }

    state.quantities.clear();

    (data || []).forEach(row => {
        state.quantities.set(`${row.item_type}:${row.item_id}`, Math.max(0, row.quantity || 0));
    });
}



async function setQuantity(type, id, quantity) {
    const user = getAppUser();
    if (!user) {
        return;
    }

    quantity = Math.max(0, Math.floor(quantity));
    const key = `${type}:${id}`;
    const previous = pendingUpdates.get(key) || Promise.resolve();

    const update = previous.then(async () => {
        const oldQuantity = getQuantity(type, id);

        state.quantities.set(key, quantity);
        updateItemQuantity(type, id);
        updateSummary();

        if (state.ownership !== "all") {
            applyFilters();
        }

        let error;

        try {
            if (quantity === 0) {
                ({ error } = await supabase
                    .from("collections")
                    .delete()
                    .eq("user_id", user.id)
                    .eq("item_type", type)
                    .eq("item_id", id));
            } else if (oldQuantity > 0) {
                ({ error } = await supabase
                    .from("collections")
                    .update({ quantity })
                    .eq("user_id", user.id)
                    .eq("item_type", type)
                    .eq("item_id", id));
            } else {
                ({ error } = await supabase
                    .from("collections")
                    .insert({
                        user_id: user.id,
                        item_type: type,
                        item_id: id,
                        quantity
                    }));
            }
        } catch (caughtError) {
            error = caughtError;
        }

        if (error) {
            console.error(`Unable to update collection quantity for ${type}:${id}:`, error);
            state.quantities.set(key, oldQuantity);
            updateItemQuantity(type, id);
            updateSummary();
            if (state.ownership !== "all") {
                applyFilters();
            }
        }
    });

    pendingUpdates.set(key, update);

    try {
        await update;
    } finally {
        if (pendingUpdates.get(key) === update) {
            pendingUpdates.delete(key);
        }
    }
}

export function getQuantity(type, id) {
    return state.quantities.get(`${type}:${id}`) || 0;
}

// ============================================================
// Data helpers
// ============================================================

function initializeSetMaps() {
    state.cardSetMap = {};
    state.chamberSetMap = {};

    Object.values(state.sets).forEach(set => {
        (set.cardIds || []).forEach(cardId => {
            state.cardSetMap[cardId] = set.id;
        });

        (set.chamberIds || []).forEach(chamberId => {
            state.chamberSetMap[chamberId] = set.id;
        });
    });
}

function initializeChambers() {
    state.chamberList = [];

    Object.entries(state.chambers || {}).forEach(([character, characterData]) => {
        Object.entries(characterData.chambers || {}).forEach(([id, data]) => {
            state.chamberList.push({
                id,
                character,
                data
            });
        });
    });
}

function updateSummary() {
    if (!summary) {
        return;
    }

    const cardTotal = Object.keys(state.cards).length;
    const chamberTotal = state.chamberList.length;
    const ownedCards = Object.values(state.cards)
        .filter(card => getQuantity("card", card.id) > 0).length;
    const ownedChambers = state.chamberList
        .filter(chamber => getQuantity("chamber", chamber.id) > 0).length;

    summary.textContent = state.subview === "cards"
        ? `${ownedCards} / ${cardTotal} owned`
        : `${ownedChambers} / ${chamberTotal} owned`;
}

function updateEmptyMessage() {
    if (!grid) {
        return;
    }

    const visible = [...grid.children].some(element => !element.hidden);
    let message = grid.querySelector(".card-collection-empty");

    if (visible) {
        message?.remove();
        return;
    }

    if (!message) {
        message = document.createElement("p");
        message.className = "card-collection-empty";
        message.textContent = "No items match the selected filters.";
        grid.appendChild(message);
    }
}

function formatLabel(value) {
    return value
        .toLowerCase()
        .replace(/_/g, " ")
        .replace(/\b\w/g, character => character.toUpperCase());
}
