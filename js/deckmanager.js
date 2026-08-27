import { supabase } from "./supabase.js";
import { showScreen, SCREENS } from "./app.js";
import { getChambers } from "./commondata.js";
import { openSavedDeck } from "./deckbuilder.js";

const FOLDER_SECTION_OPEN_KEY = "deck-manager-folders-open";

let allDecks = [];
let filteredDecks = [];
let allFolders = [];
let selectedFolder = null;
let selectedDeckFilter = "all";
let decksLoaded = false;
let decksStale = false;
let decksReady = Promise.resolve();

let activeDecksCardCache = {};

// ============================================================
// Page navigation
// ============================================================

export async function showDeckManager() {
    showScreen(SCREENS.DECK_MANAGER);
}

document.addEventListener("screenchange", event => {
    if (event.detail.screen !== SCREENS.DECK_MANAGER) {
        return;
    }

    if (!decksLoaded || decksStale) {
        decksReady = loadDecks();
    }
});

document.addEventListener("deckssaved", () => {
    decksStale = true;
    updateActiveDecksCardCache();
});


// ============================================================
// Load decks
// ============================================================

async function loadDecks() {
    const container = document.getElementById("deck-manager-list");

    if (!container) {
        return;
    }

    container.innerHTML = "<p>Loading decks...</p>";

    const {
        data: { user },
        error: userError
    } = await supabase.auth.getUser();

    if (userError) {
        console.error(
            "Unable to get authenticated user:",
            userError
        );

        renderDeckManagerMessage(
            "Unable to determine the current user."
        );

        return;
    }

    if (!user) {
        renderDeckManagerMessage(
            "Please log in to view your decks."
        );

        return;
    }

    const { data, error } = await supabase
        .from("decks")
        .select("*")
        .eq("user_id", user.id)
        .order("name", { ascending: true });

    if (error) {
        console.error("Unable to load decks:", error);

        renderDeckManagerMessage(
            "Unable to load your decks."
        );

        return;
    }

    allDecks = data || [];
    sortDecks();

    const {
        data: folders,
        error: folderError
    } = await supabase
        .from("folders")
        .select("*")
        .eq("user_id", user.id)
        .order("name", { ascending: true });

    if (folderError) {
        console.error("Unable to load folders:", folderError);
        allFolders = [];
    } else {
        allFolders = folders || [];
    }

    decksLoaded = true;
    decksStale = false;

    applyCurrentDeckFilter();
    renderFolders();
    updateDeckFilterHighlight();
    updateActiveDecksCardCache();
}

export function waitForDecks() {
    return decksReady;
}


// ============================================================
// Render
// ============================================================

function renderDecks(decks = filteredDecks) {
    const container = document.getElementById("deck-manager-list");
    container.innerHTML = "";

    if (decks.length === 0) {
        const empty = document.createElement("p");
        empty.className = "deck-manager-empty";
        empty.textContent = "You have no saved decks.";

        container.appendChild(empty);
        return;
    }

    decks.forEach(deck => {
        container.appendChild(createDeckElement(deck));
    });
}


function createDeckElement(savedDeck) {
    const element = document.createElement("article");
    element.className = "deck-manager-card";
    element.dataset.deckId = savedDeck.id;

    //Drag handle
    const dragHandle = document.createElement("span");
    dragHandle.className = "deck-manager-drag-handle";
    dragHandle.textContent = "⋮⋮";
    dragHandle.setAttribute("aria-hidden", "true");

    //Favorite button
    const favoriteButton = document.createElement("button");
    favoriteButton.type = "button";
    favoriteButton.className = "deck-manager-favorite";

    updateDeckFavoriteElement(favoriteButton, savedDeck.favorite);

    favoriteButton.addEventListener("click", () =>
        toggleDeckFavorite(savedDeck, favoriteButton)
    );

    //Information
    const information = document.createElement("div");
    information.className = "deck-manager-information";


    //Name
    const nameContainer = document.createElement("div");
    nameContainer.className = "deck-manager-name-container";

    const name = document.createElement("h3");
    name.className = "deck-manager-name";
    name.textContent = savedDeck.name || "Unnamed Deck";

    //Edit button
    const editButton = document.createElement("img");
    editButton.className = "deck-manager-name-edit-icon";
    editButton.setAttribute("aria-label", "Edit deck name");
    editButton.title = "Edit deck name";
    editButton.src = "images/icons/edit name.png";

    editButton.addEventListener("click", () => {
        beginEditingDeckName(
            savedDeck,
            nameContainer,
            name,
            editButton,
            updated
        );
    });

    nameContainer.appendChild(name);
    nameContainer.appendChild(editButton);

    //Details
    const details = document.createElement("div");
    details.className = "deck-manager-details";

    const character = document.createElement("span");
    character.className = "deck-manager-character";
    character.textContent = savedDeck.character || "No character";

    const separator = document.createElement("span");
    separator.className = "deck-manager-detail-separator";
    separator.textContent = "·";

    const updated = document.createElement("span");
    updated.className = "deck-manager-updated-date";
    updated.textContent = `Updated ${formatDeckDate(savedDeck.updated_at)}`;

    details.appendChild(character);
    details.appendChild(separator);
    details.appendChild(updated);

    information.appendChild(nameContainer);
    information.appendChild(details);

    const status = document.createElement("button");
    status.type = "button";
    status.className = `deck-manager-status deck-manager-status-${savedDeck.active ? "active" : "inactive"}`;

    status.title = savedDeck.active ? "Deactivate deck" : "Activate deck";

    const indicator = document.createElement("span");
    indicator.className = "deck-manager-status-indicator";

    const label = document.createElement("span");
    label.className = "deck-manager-status-label";
    label.textContent = savedDeck.active ? "ACTIVE" : "INACTIVE";

    status.appendChild(indicator);
    status.appendChild(label);

    status.addEventListener("click", () =>
        toggleDeckActive(savedDeck, status)
    );


    const actions = document.createElement("div");
    actions.className = "deck-manager-actions";

    const openButton = createActionButton(
        "Open",
        "open",
        () => openDeck(savedDeck)
    );

    const exportButton = createActionButton(
        "Export",
        "export",
        () => exportDeck(savedDeck)
    );

    const ttsButton = createActionButton(
        "Export to TTS",
        "export-tts",
        () => exportDeckToTTS(savedDeck)
    );
    ttsButton.disabled = true;

    const deleteButton = createActionButton(
        "Delete",
        "delete",
        () => deleteDeck(savedDeck)
    );

    actions.appendChild(openButton);
    actions.appendChild(exportButton);
    actions.appendChild(ttsButton);
    actions.appendChild(deleteButton);

    const identity = document.createElement("div");
    identity.className = "deck-manager-identity";

    identity.appendChild(dragHandle);
    identity.appendChild(favoriteButton);
    identity.appendChild(information);

    const rightSide = document.createElement("div");
    rightSide.className = "deck-manager-right";

    const folderSelect = createDeckFolderSelector(savedDeck);

    rightSide.appendChild(status);
    rightSide.appendChild(folderSelect);
    rightSide.appendChild(actions);

    element.appendChild(identity);
    element.appendChild(rightSide);

    return element;
}

function renderFolders() {
    const container = document.getElementById("deck-folder-list");

    if (!container) {
        return;
    }

    container.innerHTML = "";

    allFolders.forEach(folder => {
        const row = document.createElement("div");
        row.className = "deck-manager-folder-row";

        const folderButton = document.createElement("button");
        folderButton.type = "button";
        folderButton.className = "deck-manager-folder";
        folderButton.textContent = folder.name;

        folderButton.classList.toggle(
            "selected",
            selectedFolder?.id === folder.id
        );

        folderButton.addEventListener("click", () => {
            selectFolder(folder);
        });

        const editButton = document.createElement("button");
        editButton.type = "button";
        editButton.className = "deck-manager-folder-edit";
        editButton.title = "Edit folder name";
        editButton.setAttribute(
            "aria-label",
            "Edit folder name"
        );

        editButton.innerHTML = `
            <img
                src="images/icons/edit name.png"
                alt=""
                aria-hidden="true"
            >
        `;

        editButton.addEventListener("click", event => {
            event.stopPropagation();

            beginEditingFolderName(
                folder,
                row,
                folderButton,
                editButton
            );
        });

        const deleteButton = document.createElement("button");
        deleteButton.type = "button";
        deleteButton.className = "deck-manager-folder-delete";
        deleteButton.title = `Delete ${folder.name}`;
        deleteButton.setAttribute(
            "aria-label",
            `Delete ${folder.name}`
        );

        deleteButton.innerHTML = `
            <svg viewBox="0 0 24 24" aria-hidden="true">
                <path d="M5 7h14M10 4h4l1 3H9l1-3zM7 7l1 13h8l1-13M10 10v7M14 10v7"/>
            </svg>
        `;

        deleteButton.addEventListener("click", event => {
            event.stopPropagation();
            deleteFolder(folder);
        });

        row.appendChild(folderButton);
        row.appendChild(editButton);
        row.appendChild(deleteButton);

        container.appendChild(row);
    });
}

async function beginEditingFolderName(
    folder,
    row,
    button,
    editButton
) {
    if (row.querySelector("input")) {
        return;
    }

    const originalName = folder.name;
    const input = document.createElement("input");

    input.type = "text";
    input.className = "deck-folder-name-input";
    input.value = originalName;
    input.setAttribute("aria-label", "Folder name");
    input.maxLength = 50;

    let cancelled = false;

    const finishEditing = async () => {
        if (!row.contains(input)) {
            return;
        }

        const value = input.value.trim();

        if (cancelled || !value) {
            button.textContent = originalName;
            input.replaceWith(button);
            editButton.style.display = "";
            return;
        }

        if (value === originalName) {
            button.textContent = originalName;
            input.replaceWith(button);
            editButton.style.display = "";
            return;
        }

        const { error } = await supabase
            .from("folders")
            .update({ name: value })
            .eq("id", folder.id);

        if (error) {
            console.error(
                "Unable to update folder name:",
                error
            );

            showNotification("Unable to update folder name.", "error");

            button.textContent = originalName;
            input.replaceWith(button);
            editButton.style.display = "";
            return;
        }

        folder.name = value;

        button.textContent = folder.name;
        input.replaceWith(button);
        editButton.style.display = "";

        allFolders.sort((a, b) =>
            a.name.localeCompare(b.name)
        );

        renderFolders();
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

    button.replaceWith(input);
    editButton.style.display = "none";

    input.focus();
    input.select();
}

function applyDeckFilters() {
    filteredDecks = [...allDecks];

    renderDecks();
}


function createActionButton(label, action, handler) {
    const button = document.createElement("button");

    button.type = "button";
    button.className = "deck-manager-action";

    button.dataset.action = action;
    button.textContent = label;

    button.addEventListener("click", handler);

    return button;
}

async function beginEditingDeckName(
    savedDeck,
    container,
    label,
    editButton,
    updatedElement
) {
    if (container.querySelector("input")) {
        return;
    }

    const originalName = savedDeck.name || "";
    const input = document.createElement("input");

    input.type = "text";
    input.className = "deck-name-input";
    input.value = originalName;
    input.setAttribute("aria-label", "Deck name");

    let cancelled = false;

    const finishEditing = async () => {
        if (!container.contains(input)) {
            return;
        }

        const value = input.value.trim();

        if (cancelled || !value) {
            label.textContent = originalName;
            input.replaceWith(label);
            editButton.style.display = "";
            return;
        }

        if (value === originalName) {
            label.textContent = originalName;
            input.replaceWith(label);
            editButton.style.display = "";
            return;
        }

        const { data, error } = await supabase
            .from("decks")
            .update({
                name: value
            })
            .eq("id", savedDeck.id)
            .select()
            .single();

        if (error) {
            console.error(
                "Unable to update deck name:",
                error
            );

            showNotification("Unable to update deck name.", "error");

            label.textContent = originalName;
            input.replaceWith(label);
            editButton.style.display = "";
            return;
        }

        savedDeck.name = data.name;
        savedDeck.updated_at = data.updated_at;

        label.textContent = savedDeck.name;

        if (updatedElement) {
            updatedElement.textContent =
                `Updated ${formatDeckDate(savedDeck.updated_at)}`;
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

function createDeckFolderSelector(savedDeck) {
    const select = document.createElement("select");

    select.className = "deck-manager-folder-select";
    select.setAttribute(
        "aria-label",
        "Assign deck to folder"
    );

    populateFolderOptions(
        select,
        savedDeck.folder_id
    );

    select.addEventListener("change", () => {
        updateDeckFolder(
            savedDeck,
            select.value || null
        );
    });

    return select;
}


function populateFolderOptions(select, selectedFolderId) {
    select.innerHTML = "";

    const unfiled = document.createElement("option");

    unfiled.value = "";
    unfiled.textContent = "No Folder";

    select.appendChild(unfiled);

    allFolders.forEach(folder => {
        const option = document.createElement("option");

        option.value = folder.id;
        option.textContent = folder.name;

        select.appendChild(option);
    });

    select.value = selectedFolderId || "";
}


// ============================================================
// Helpers
// ============================================================

function getDeckCardCount(cards) {
    if (!cards || typeof cards !== "object") {
        return 0;
    }

    return Object.values(cards)
        .reduce(
            (total, quantity) =>
                total + Number(quantity || 0),
            0
        );
}


function renderDeckManagerMessage(message) {
    const container =
        document.getElementById("deck-manager-list");

    container.innerHTML = "";

    const element =
        document.createElement("p");

    element.className =
        "deck-manager-message";

    element.textContent = message;

    container.appendChild(element);
}

function formatDeckDate(dateString) {
    if (!dateString) {
        return "Never updated";
    }

    return new Date(dateString).toLocaleString(undefined, {
        month: "short",
        day: "numeric",
        year: "numeric",
        hour: "numeric",
        minute: "2-digit"
    });
}


// ============================================================
// Deck actions
// ============================================================

async function openDeck(savedDeck) {
    const success = await openSavedDeck({
        id: savedDeck.id,
        name: savedDeck.name,
        character: savedDeck.character,
        chamber: savedDeck.chamber
            ? {
                id: savedDeck.chamber,
                character: savedDeck.character
            }
            : null,
        cards: savedDeck.cards
    });

    if (!success) {
        showNotification("Unable to open deck.", "error");
    }
}

export function exportDeck(savedDeck) {
    const deckData = {
        name: savedDeck.name,
        cards: savedDeck.cards,
        chamber: savedDeck.chamber
    };

    const json = JSON.stringify(deckData, null, 2);

    const blob = new Blob([json], {
        type: "application/json"
    });

    const url = URL.createObjectURL(blob);

    const link = document.createElement("a");
    link.href = url;
    link.download = `${savedDeck.name || "deck"}.json`;

    document.body.appendChild(link);
    link.click();
    link.remove();

    URL.revokeObjectURL(url);
}


function exportDeckToTTS(savedDeck) {
    console.log(
        "Export deck to TTS:",
        savedDeck
    );

    // TTS export functionality will be implemented next.
}


async function deleteDeck(savedDeck) {
    const deckName = savedDeck.name || "this deck";

    const wasDeckActive = savedDeck.active;

    const { error } = await supabase
        .from("decks")
        .delete()
        .eq("id", savedDeck.id);

    if (error) {
        console.error(
            "Unable to delete deck:",
            error
        );

        showNotification("Unable to delete deck.", "error");
        return;
    }

    // Remove from local data
    allDecks = allDecks.filter(
        deck => deck.id !== savedDeck.id
    );

    filteredDecks = filteredDecks.filter(
        deck => deck.id !== savedDeck.id
    );

    // Remove only this deck's element from the DOM
    const element = document.querySelector(
        `.deck-manager-card[data-deck-id="${savedDeck.id}"]`
    );

    if (element) {
        element.remove();
    }

    // Show the empty message if this was the last
    // deck in the current view.
    if (filteredDecks.length === 0) {
        renderDecks(filteredDecks);
    }

    if(wasDeckActive) {
        updateActiveDecksCardCache();
    }
}

async function toggleDeckActive(savedDeck, status) {
    const active = !savedDeck.active;

    const { error } = await supabase
        .from("decks")
        .update({ active })
        .eq("id", savedDeck.id);

    if (error) {
        console.error(
            "Unable to update deck status:",
            error
        );

        showNotification("Unable to update deck status.", "error");
        return;
    }

    savedDeck.active = active;

    applyCurrentDeckFilter();
    updateActiveDecksCardCache();
}

async function toggleDeckFavorite(savedDeck, button) {
    const favorite = !savedDeck.favorite;

    const { error } = await supabase
        .from("decks")
        .update({ favorite })
        .eq("id", savedDeck.id);

    if (error) {
        console.error(
            "Unable to update deck favorite:",
            error
        );

        showNotification("Unable to update deck favorite.", "error");
        return;
    }

    savedDeck.favorite = favorite;
    applyCurrentDeckFilter();
}


function updateDeckFavoriteElement(button, favorite) {
    button.textContent = favorite ? "★" : "☆";
    button.title = favorite ? "Unfavorite" : "Favorite";
    button.setAttribute(
        "aria-label",
        favorite ? "Unfavorite deck" : "Favorite deck"
    );

    button.classList.toggle("active", favorite);
}


// ============================================================
// Import
// ============================================================

document.addEventListener("DOMContentLoaded", () => {
    setupDeckManagerControls();
    setupFolderSection();
    setupDeckFilters();

    if(!decksLoaded) {
        decksReady = loadDecks();
    }
});

function setupDeckManagerControls() {
    const importButton = document.getElementById("import-deck-button");
    const importFileInput = document.getElementById("import-deck-file");

    if (!importButton || !importFileInput) {
        return;
    }

    importButton.addEventListener("click", () => {
        importFileInput.click();
    });

    importFileInput.addEventListener("change", async () => {
        const file = importFileInput.files[0];

        if (!file) {
            return;
        }

        const importedDeck = await importDeck(file);

        if (importedDeck) {
            allDecks.push(importedDeck);
            sortDecks();

            applyCurrentDeckFilter();
            updateActiveDecksCardCache();
            showNotification("Deck imported.", "info");
        }

        importFileInput.value = "";
    });

    const newFolderButton = document.getElementById("new-folder-button");

    if (newFolderButton) {
        newFolderButton.addEventListener("click", createFolder);
    }
}

function setupFolderSection() {
    const section = document.querySelector(".deck-manager-folders");
    const header = section?.querySelector("h3");

    if (!section || !header) {
        return;
    }

    const savedState =
        localStorage.getItem(FOLDER_SECTION_OPEN_KEY);

    const open = savedState !== "false";

    header.classList.add("deck-manager-folders-header");
    header.setAttribute("role", "button");
    header.setAttribute("tabindex", "0");

    const arrow = document.createElement("span");
    arrow.className = "deck-manager-folders-arrow";
    arrow.setAttribute("aria-hidden", "true");

    header.prepend(arrow);

    header.addEventListener("click", () => {
        const currentlyOpen =
            !section.classList.contains("collapsed");

        setFolderSectionOpen(
            section,
            header,
            !currentlyOpen
        );
    });

    header.addEventListener("keydown", event => {
        if (event.key === "Enter" || event.key === " ") {
            event.preventDefault();

            const currentlyOpen =
                !section.classList.contains("collapsed");

            setFolderSectionOpen(
                section,
                header,
                !currentlyOpen
            );
        }
    });

    setFolderSectionOpen(section, header, open);
}

function setupDeckFilters() {
    document
        .querySelectorAll("[data-deck-filter]")
        .forEach(button => {
            button.addEventListener("click", () => {
                const filter = button.dataset.deckFilter;
                switch (filter) {
                    case "all":
                        selectAllDecks();
                        break;

                    case "favorites":
                        selectFavoriteDecks();
                        break;

                    case "active":
                        selectActiveDecks();
                        break;

                    case "inactive":
                        selectInactiveDecks();
                        break;
                }
            });
        });
}


function setFolderSectionOpen(section, header, open) {
    section.classList.toggle("collapsed", !open);

    header.setAttribute("aria-expanded", String(open));

    localStorage.setItem(
        FOLDER_SECTION_OPEN_KEY,
        String(open)
    );
}

async function importDeck(file) {
    try {
        const text = await file.text();
        const importedDeck = JSON.parse(text);

        // Validate imported deck structure
        if (
            typeof importedDeck.name !== "string" ||
            typeof importedDeck.cards !== "object" ||
            importedDeck.cards === null ||
            typeof importedDeck.chamber !== "string"
        ) {
            throw new Error("Invalid deck file.");
        }

        // Make sure the chamber exists
        const chambers = await getChambers();
        const chamber = importedDeck.chamber && Object.values(chambers ?? {}).some(({ chambers = {} }) =>
            importedDeck.chamber in chambers
        );

        if (!chamber) {
            throw new Error(
                `Unknown chamber: ${importedDeck.chamber}`
            );
        }

        // Get authenticated user
        const {
            data: { user },
            error: userError
        } = await supabase.auth.getUser();

        if (userError) {
            throw userError;
        }

        if (!user) {
            throw new Error("No authenticated user.");
        }

        // Always create a new deck
        const deckData = {
            user_id: user.id,
            name: importedDeck.name,
            character: chamber.character,
            chamber: importedDeck.chamber,
            cards: importedDeck.cards
        };

        const { data, error } = await supabase
            .from("decks")
            .insert(deckData)
            .select()
            .single();

        if (error) {
            throw error;
        }

        return data;

    } catch (error) {
        console.error("Unable to import deck:", error);
        return null;
    }
}

// ============================================================
// Folders
// ============================================================

async function createFolder() {
    const container = document.getElementById("deck-folder-list");
    const newFolderButton = document.getElementById("new-folder-button");

    if (!container || !newFolderButton) {
        return;
    }

    // Don't allow multiple folder editors.
    if (container.querySelector(".deck-folder-create")) {
        return;
    }

    const editor = document.createElement("div");
    editor.className = "deck-folder-create";

    const input = document.createElement("input");
    input.type = "text";
    input.className = "deck-folder-create-input";
    input.placeholder = "Folder name...";
    input.maxLength = 50;
    input.setAttribute("aria-label", "New folder name");

    const saveButton = document.createElement("button");
    saveButton.type = "button";
    saveButton.className = "deck-folder-create-save";
    saveButton.textContent = "✓";
    saveButton.title = "Create folder";
    saveButton.setAttribute("aria-label", "Create folder");

    const cancelButton = document.createElement("button");
    cancelButton.type = "button";
    cancelButton.className = "deck-folder-create-cancel";
    cancelButton.textContent = "×";
    cancelButton.title = "Cancel";
    cancelButton.setAttribute("aria-label", "Cancel");

    editor.appendChild(input);
    editor.appendChild(saveButton);
    editor.appendChild(cancelButton);

    newFolderButton.before(editor);

    let finished = false;

    const cancel = () => {
        if (finished) {
            return;
        }

        finished = true;
        editor.remove();
        newFolderButton.style.display = "";
    };

    const save = async () => {
        if (finished) {
            return;
        }

        const name = input.value.trim();

        if (!name) {
            input.focus();
            return;
        }

        saveButton.disabled = true;
        cancelButton.disabled = true;
        input.disabled = true;

        const {
            data: { user },
            error: userError
        } = await supabase.auth.getUser();

        if (userError || !user) {
            console.error(
                "Unable to determine authenticated user:",
                userError
            );

            showNotification("Unable to create folder.", "error");

            saveButton.disabled = false;
            cancelButton.disabled = false;
            input.disabled = false;
            input.focus();

            return;
        }

        const { data, error } = await supabase
            .from("folders")
            .insert({
                user_id: user.id,
                name
            })
            .select()
            .single();

        if (error) {
            console.error("Unable to create folder:", error);
            showNotification("Unable to create folder.", "error");

            saveButton.disabled = false;
            cancelButton.disabled = false;
            input.disabled = false;
            input.focus();

            return;
        }

        finished = true;

        allFolders.push(data);

        allFolders.sort((a, b) =>
            a.name.localeCompare(b.name)
        );

        editor.remove();
        newFolderButton.style.display = "";

        renderFolders();
        renderDecks(filteredDecks);
    };

    saveButton.addEventListener("click", save);
    cancelButton.addEventListener("click", cancel);

    input.addEventListener("keydown", event => {
        if (event.key === "Enter") {
            event.preventDefault();
            save();
        } else if (event.key === "Escape") {
            event.preventDefault();
            cancel();
        }
    });

    newFolderButton.style.display = "none";

    input.focus();
}

async function deleteFolder(folder) {
    const confirmed = confirm(
        `Delete the folder "${folder.name}"?\n\n` +
        `Decks in this folder will not be deleted. ` +
        `They will become unfiled.`
    );

    if (!confirmed) {
        return;
    }

    const { error: deckError } = await supabase
        .from("decks")
        .update({ folder_id: null })
        .eq("folder_id", folder.id);

    if (deckError) {
        console.error(
            "Unable to reassign decks before folder deletion:",
            deckError
        );
        showNotification("Unable to reassign deck for folder deletion.", "error");
        return;
    }

    const { error: folderError } = await supabase
        .from("folders")
        .delete()
        .eq("id", folder.id);

    if (folderError) {
        console.error(
            "Unable to delete folder:",
            folderError
        );
        showNotification("Unable to delete folder.", "error");
        return;
    }

    allFolders = allFolders.filter(
        existingFolder => existingFolder.id !== folder.id
    );

    // Keep local deck data synchronized
    allDecks.forEach(deck => {
        if (deck.folder_id === folder.id) {
            deck.folder_id = null;
        }
    });

    if (selectedFolder?.id === folder.id) {
        selectedFolder = null;
        selectedDeckFilter = "all";
        filteredDecks = allDecks;
    }

    renderFolders();
    renderDecks(filteredDecks);
    updateDeckFilterHighlight();
}

function selectFolder(folder) {
    selectedFolder = folder;
    selectedDeckFilter = null;

    const title = document.getElementById("deck-manager-title");

    if (title) {
        title.textContent = folder.name;
    }

    filteredDecks = allDecks.filter(
        deck => deck.folder_id === folder.id
    );

    renderDecks(filteredDecks);
    renderFolders();
    updateDeckFilterHighlight();
}

function selectAllDecks() {
    selectedFolder = null;
    selectedDeckFilter = "all";

    const title = document.getElementById("deck-manager-title");

    if (title) {
        title.textContent = "All Decks";
    }

    filteredDecks = allDecks;

    renderDecks(filteredDecks);
    renderFolders();
    updateDeckFilterHighlight();
}

function selectFavoriteDecks() {
    selectedFolder = null;
    selectedDeckFilter = "favorites";

    const title = document.getElementById("deck-manager-title");

    if (title) {
        title.textContent = "Favorite Decks";
    }

    filteredDecks = allDecks.filter(
        deck => deck.favorite === true
    );

    renderDecks(filteredDecks);
    renderFolders();
    updateDeckFilterHighlight();
}


function selectActiveDecks() {
    selectedFolder = null;
    selectedDeckFilter = "active";

    const title = document.getElementById("deck-manager-title");

    if (title) {
        title.textContent = "Active Decks";
    }

    filteredDecks = allDecks.filter(
        deck => deck.active === true
    );

    renderDecks(filteredDecks);
    renderFolders();
    updateDeckFilterHighlight();
}


function selectInactiveDecks() {
    selectedFolder = null;
    selectedDeckFilter = "inactive";

    const title = document.getElementById("deck-manager-title");

    if (title) {
        title.textContent = "Inactive Decks";
    }

    filteredDecks = allDecks.filter(
        deck => deck.active !== true
    );

    renderDecks(filteredDecks);
    renderFolders();
    updateDeckFilterHighlight();
}

function updateDeckFilterHighlight() {
    document
        .querySelectorAll("[data-deck-filter]")
        .forEach(button => {
            button.classList.toggle(
                "selected",
                button.dataset.deckFilter === selectedDeckFilter
            );
        });
}

async function updateDeckFolder(savedDeck, folderId) {
    const { error } = await supabase
        .from("decks")
        .update({
            folder_id: folderId
        })
        .eq("id", savedDeck.id);

    if (error) {
        console.error(
            "Unable to update deck folder:",
            error
        );

        showNotification("Unable to update deck folder.", "error");
        return;
    }

    savedDeck.folder_id = folderId;

    applyCurrentDeckFilter();
}

function applyCurrentDeckFilter() {
    if (selectedFolder) {
        filteredDecks = allDecks.filter(
            deck => deck.folder_id === selectedFolder.id
        );
    } else {
        switch (selectedDeckFilter) {
            case "favorites":
                filteredDecks = allDecks.filter(
                    deck => deck.favorite === true
                );
                break;

            case "active":
                filteredDecks = allDecks.filter(
                    deck => deck.active === true
                );
                break;

            case "inactive":
                filteredDecks = allDecks.filter(
                    deck => deck.active !== true
                );
                break;

            case "all":
            default:
                filteredDecks = allDecks;
                break;
        }
    }

    renderDecks(filteredDecks);
}

function sortDecks() {
    allDecks.sort((a, b) =>
        (a.name || "").localeCompare(b.name || "")
    );
}

function updateActiveDecksCardCache() {
    activeDecksCardCache = {};

    allDecks
        .filter(deck => deck.active === true)
        .forEach(deck => {
            activeDecksCardCache[deck.id] = {};
            Object.entries(deck.cards).forEach(([cardId, quantity]) => {
                activeDecksCardCache[deck.id][cardId] = Number(quantity || 0);
            });
        });
}

export function getActiveDecksCardCount(cardId, excludeDeckId = null) {
    return Object.entries(activeDecksCardCache)
            .reduce((total, [deckId, deckCards]) => {
                if (deckId === excludeDeckId) {
                    return total;
                }

                return total + (deckCards[cardId] || 0);
            }, 0);
}