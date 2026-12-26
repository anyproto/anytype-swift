'use strict';
window.renderLatex = async (formula, fontSize, foreground) => {
    const container = document.getElementById('formula');
    container.replaceChildren();
    if (typeof formula !== 'string' || !formula.trim() || new TextEncoder().encode(formula).length > 8192 ||
        typeof fontSize !== 'number' || !Number.isFinite(fontSize) || fontSize < 8 || fontSize > 80 ||
        typeof foreground !== 'string' || !/^#[0-9a-f]{6}$/i.test(foreground)) {
        return null;
    }
    try {
        const rendered = document.createElement('div');
        katex.render(formula, rendered, {
            displayMode: true,
            output: 'htmlAndMathml',
            throwOnError: true,
            trust: false,
            maxExpand: 1000,
            maxSize: 20,
            macros: Object.create(null),
        });
        if (rendered.querySelector('a, img, image, audio, video, script, style, link, iframe, object, embed, foreignObject, form, [href], [src], [srcset], [xlink\\:href]')) {
            return null;
        }
        container.style.fontSize = `${fontSize}px`;
        container.style.color = foreground;
        container.appendChild(rendered);
        await document.fonts.ready;
        const height = Math.ceil(container.getBoundingClientRect().height);
        return Number.isFinite(height) && height > 0 && height <= 640 ? height : null;
    } catch {
        container.replaceChildren();
        return null;
    }
};
