const CARD_DATA_URL = "data/cards.json";
const CHAMBER_DATA_URL = "data/characters.json";
const SET_DATA_URL = "data/sets.json";

let cards = null;
let chambers = null;
let sets = null;

let cardsPromise = null;
let chambersPromise = null;
let setsPromise = null;


// ============================================================
// Cards
// ============================================================

async function loadCardData() {
    if (!cardsPromise) {
        cardsPromise = fetch(CARD_DATA_URL)
            .then(response => {
                if (!response.ok) {
                    throw new Error("Unable to load cards.json");
                }

                return response.json();
            })
            .then(data => {
                cards = data;

                console.log(
                    "Loaded cards:",
                    Object.keys(cards).length
                );

                return cards;
            });
    }

    return cardsPromise;
}


export async function getCards() {
    if (!cards) {
        await loadCardData();
    }

    return cards;
}


// ============================================================
// Chambers
// ============================================================

async function loadChamberData() {
    if (!chambersPromise) {
        chambersPromise = fetch(CHAMBER_DATA_URL)
            .then(response => {
                if (!response.ok) {
                    throw new Error("Unable to load chambers.json");
                }

                return response.json();
            })
            .then(data => {
                chambers = data;

                console.log(
                    "Loaded chambers:",
                    Object.keys(chambers).length
                );

                return chambers;
            });
    }

    return chambersPromise;
}


export async function getChambers() {
    if (!chambers) {
        await loadChamberData();
    }

    return chambers;
}

// ============================================================
// Sets
// ============================================================

async function loadSetData() {
    if (!setsPromise) {
        setsPromise = fetch(SET_DATA_URL)
            .then(response => {
                if (!response.ok) {
                    throw new Error("Unable to load sets.json");
                }

                return response.json();
            })
            .then(data => {
                sets = data;

                console.log(
                    "Loaded sets:",
                    Object.keys(sets).length
                );

                return sets;
            });
    }

    return setsPromise;
}


export async function getSets() {
    if (!sets) {
        await loadSetData();
    }

    return sets;
}