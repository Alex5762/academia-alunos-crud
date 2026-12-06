(() => {
    const selector = '.table-scroll';

    document.addEventListener('keydown', (event) => {
        const region = event.target;

        if (!(region instanceof HTMLElement) || !region.matches(selector)) {
            return;
        }

        const maxScrollLeft = region.scrollWidth - region.clientWidth;
        if (maxScrollLeft <= 0) {
            return;
        }

        const step = Math.max(48, Math.floor(region.clientWidth * 0.75));
        let nextScrollLeft;

        switch (event.key) {
            case 'ArrowRight':
                nextScrollLeft = Math.min(maxScrollLeft, region.scrollLeft + step);
                break;
            case 'ArrowLeft':
                nextScrollLeft = Math.max(0, region.scrollLeft - step);
                break;
            case 'Home':
                nextScrollLeft = 0;
                break;
            case 'End':
                nextScrollLeft = maxScrollLeft;
                break;
            default:
                return;
        }

        if (nextScrollLeft === region.scrollLeft) {
            return;
        }

        event.preventDefault();
        region.scrollTo({ left: nextScrollLeft, behavior: 'auto' });
    });
})();
