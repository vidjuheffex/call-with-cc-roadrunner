/** Enhance the existing links in place. Direct links work without scripting. */
const archive = document.querySelector("#archive");
const filters = archive.querySelector(".filters");
const query = archive.querySelector(".query");
const input = query.querySelector("input");
const buttons = [...filters.querySelectorAll("button")];
const cards = [...archive.querySelectorAll(".card")];
const search = document.querySelector(".search-link");
let selected = buttons[0];

/** Keep the featured essay in search results without duplicating it on the homepage. */
function filter() {
    const term = input.value.trim().toLowerCase();
    let matches = 0;
    for (const button of buttons) {
        button.setAttribute("aria-pressed", String(button === selected));
    }
    for (const card of cards) {
        const topic = selected === buttons[0] || selected.textContent === card.dataset.topic;
        const featured = card.hasAttribute("data-featured");
        card.hidden = !topic || !card.textContent.toLowerCase().includes(term)
            || (featured && selected === buttons[0] && query.hidden);
        if (!card.hidden) matches++;
    }
    archive.querySelector(".empty").hidden = matches > 0;
}

/** Opening search from any page puts the caret in the archive field. */
function showSearch() {
    query.hidden = false;
    selected = buttons[0];
    filter();
    archive.scrollIntoView();
    input.focus({preventScroll: true});
}

/** Clear the term and return focus to the toolbar. */
function closeSearch() {
    query.hidden = true;
    input.value = "";
    if (location.hash === "#search") history.replaceState(null, "", location.pathname);
    filter();
    selected.focus();
}

filters.hidden = false;
for (const button of buttons) {
    button.addEventListener("click", () => {
        selected = button;
        filter();
    });
}
input.addEventListener("input", filter);
query.querySelector("button").addEventListener("click", closeSearch);
search.addEventListener("click", event => {
    event.preventDefault();
    showSearch();
});
document.addEventListener("keydown", event => {
    if (event.key === "Escape" && !query.hidden) closeSearch();
    if (event.key === "/" && event.target !== input && !event.ctrlKey && !event.metaKey) {
        event.preventDefault();
        showSearch();
    }
});
filter();
if (location.hash === "#search") showSearch();
