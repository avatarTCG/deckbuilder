import {
    getAppUser,
    showScreen,
    setDeckBuilderSubview,
    getDeckBuilderSubview,
    SCREENS,
    DECK_BUILDER_SUBVIEWS
} from "./app.js";
import { getQuantity, waitForCollection } from "./cardcollection.js";
import { getSets } from "./commondata.js";
import {
    setFilterCollection,
    showDeckBuilderForCharacter,
    shouldFilterCollection
} from "./deckbuilder.js";


const CHARACTER_DATA_URL = "data/characters.json";
const CHAMBER_IMAGE_PATH = "images/chambers/";
const SELECTED_SETS_KEY = "selected-sets";

let characters = {};

let sets = {};
let chamberSetMap = {};
let selectedSets = new Set();

document.addEventListener("DOMContentLoaded", async () => {
    try {
        if(getAppUser()) {
            await waitForCollection();
        }
        await loadChamberData();

        sets = await getSets();
        initializeSetMap();
        initializeSetFilters();
        initializeCollectionFilter();
        renderCharacters();
    } catch (error) {
        console.error(error);

        document.getElementById("character-grid").innerHTML =
            "<p>Unable to load character data.</p>";
    }
});

async function selectCharacter(key) {
    await showDeckBuilderForCharacter(key);
}

async function loadChamberData() {
    const response = await fetch(CHARACTER_DATA_URL);
    if (!response.ok) {
        throw new Error("Unable to load characters.json");
    }
    characters = await response.json();
}

export function renderCharacters() {
    const grid = document.getElementById("character-grid");
    grid.innerHTML = "";

    Object.entries(characters)
        .filter(([, character]) => isCharacterVisible(character))
        .sort(([, characterA], [, characterB]) =>
            characterA.character.localeCompare(characterB.character) ||
            characterA.name.localeCompare(characterB.name)
        )
        .forEach(([key, character]) => {
            const choice = document.createElement("button");
            choice.className = "character-choice";
            choice.type = "button";

            const image = document.createElement("img");
            image.src = `${CHAMBER_IMAGE_PATH}${key}/Front.png`;
            image.alt = character.name;

            choice.appendChild(image);

            choice.addEventListener("click", () => {
                selectCharacter(key);
            });

            grid.appendChild(choice);
        });
}

function initializeSetMap() {
    chamberSetMap = {};

    Object.values(sets).forEach(set => {
        set.chamberIds.forEach(chamberId => {
            chamberSetMap[chamberId] = set.id;
        });
    });
}

export function resetCharacterSelectSetFilters() {
    initializeSetFilters();
    initializeCollectionFilter();
    renderCharacters();
}

function initializeSetFilters() {
    const container = document.getElementById("character-set-filters");

    if (!container) {
        return;
    }

    container.innerHTML = "";

    const savedSets = localStorage.getItem(SELECTED_SETS_KEY);

    if (savedSets) {
        selectedSets = new Set(JSON.parse(savedSets));
    } else {
        selectedSets = new Set(["AME"]);
    }

    Object.values(sets)
        .sort((a, b) => a.name.localeCompare(b.name))
        .forEach(set => {
            const label = document.createElement("label");

            const checkbox = document.createElement("input");
            checkbox.type = "checkbox";
            checkbox.name = "character-set";
            checkbox.value = set.id;
            checkbox.checked = selectedSets.has(set.id);

            if (checkbox.checked) {
                selectedSets.add(set.id);
            }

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

                renderCharacters();
            });

            label.appendChild(checkbox);
            label.appendChild(
                document.createTextNode(set.name)
            );

            container.appendChild(label);
        });
}

function initializeCollectionFilter() {
    const collectionContainer = document.getElementById("character-collection-filter");
    if(!collectionContainer) {
        return;
    }
    collectionContainer.innerHTML = "";

    const collectionLabel = document.createElement("label");
    const collectionCheckBox = document.createElement("input");
    collectionCheckBox.type = "checkbox";
    collectionCheckBox.name = "character-collection-filter";
    collectionCheckBox.checked = shouldFilterCollection();

    collectionCheckBox.addEventListener("change", async () => {
        setFilterCollection(collectionCheckBox.checked);
        renderCharacters();
    });

    collectionLabel.appendChild(collectionCheckBox);
    collectionLabel.appendChild(document.createTextNode("Use Collection"));
    collectionContainer.appendChild(collectionLabel);
}

function isCharacterVisible(character) {
    return Object.keys(character.chambers || {}).some(chamberId => {
        return selectedSets.has(chamberSetMap[chamberId]) &&
        (!shouldFilterCollection() || getQuantity("chamber", chamberId) > 0)
    });
}
