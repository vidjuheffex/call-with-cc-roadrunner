/** Prepare a static frame and fit the headline between the masthead and byline. */
async () => {
    await document.fonts.ready;
    for (const image of document.images) {
        await image.decode();
        if (/\.gif$/i.test(image.src)) {
            const frame = await createImageBitmap(await (await fetch(image.src)).blob());
            const canvas = document.createElement('canvas');
            canvas.width = frame.width;
            canvas.height = frame.height;
            canvas.getContext('2d').drawImage(frame, 0, 0);
            frame.close();
            image.src = canvas.toDataURL();
            await image.decode();
        }
    }

    const title = document.querySelector('h1');
    const copy = title.parentElement;
    const initial = parseFloat(getComputedStyle(title).fontSize);
    for (let size = initial; size >= 20; size -= 2) {
        title.style.fontSize = size + 'px';
        if (copy.scrollHeight <= copy.clientHeight && copy.scrollWidth <= copy.clientWidth) return;
    }
    throw Error('Oversized card copy: ' + title.innerText);
}
