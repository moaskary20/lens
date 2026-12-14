(() => {
    const reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    let sidebarPlayed = false;

    const mark = (selector, animation, step = 70) => {
        document.querySelectorAll(selector).forEach((el, index) => {
            if (el.dataset.lensMotion) {
                return;
            }

            el.dataset.lensMotion = '1';
            el.setAttribute('data-aos', animation);
            el.setAttribute('data-aos-delay', String(Math.min(index * step, 420)));
            el.setAttribute('data-aos-duration', '650');
        });
    };

    const decorate = () => {
        mark('.fi-wi-stats-overview-stat', 'fade-up', 90);
        mark('.fi-wi-widget, .fi-section, .fi-ta-ctn, .fi-fo-component-ctn', 'fade-up', 60);
        mark('.fi-ta-row', 'fade-up', 28);
        mark('.fi-simple-card', 'zoom-in', 0);
    };

    const initAos = () => {
        if (!window.AOS || reduced) {
            return;
        }

        if (!document.body.dataset.aosReady) {
            window.AOS.init({
                duration: 650,
                easing: 'ease-out-cubic',
                once: true,
                offset: 28,
                disable: reduced,
            });
            document.body.dataset.aosReady = '1';
        } else {
            window.AOS.refreshHard();
        }
    };

    const playSidebar = () => {
        if (reduced || sidebarPlayed || !window.anime) {
            return;
        }

        const items = document.querySelectorAll('.fi-sidebar-item, .fi-sidebar-group-btn');
        if (!items.length) {
            return;
        }

        sidebarPlayed = true;
        window.anime({
            targets: items,
            opacity: [0, 1],
            delay: window.anime.stagger(18, { start: 40 }),
            duration: 360,
            easing: 'easeOutCubic',
        });
    };

    const playLogin = () => {
        if (reduced || !window.anime) {
            return;
        }

        const stage = document.querySelector('.lens-login');
        const card = document.querySelector('.lens-login .fi-simple-page-content, .fi-simple-card');
        if (!card || card.dataset.lensLogin) {
            return;
        }

        card.dataset.lensLogin = '1';
        window.anime({
            targets: card,
            translateY: [28, 0],
            opacity: [0, 1],
            duration: 780,
            easing: 'easeOutExpo',
        });

        const fields = card.querySelectorAll('.fi-fo-field-wrp, .fi-ac-btn-action, .fi-btn');
        if (fields.length) {
            window.anime({
                targets: fields,
                translateY: [14, 0],
                opacity: [0, 1],
                delay: window.anime.stagger(70, { start: 180 }),
                duration: 520,
                easing: 'easeOutCubic',
            });
        }

        if (stage) {
            window.anime({
                targets: '.lens-login-copy > *',
                translateY: [18, 0],
                opacity: [0, 1],
                delay: window.anime.stagger(90),
                duration: 700,
                easing: 'easeOutExpo',
            });
        }

        window.anime({
            targets: '.lens-orb',
            scale: [0.85, 1.08],
            opacity: [0.35, 0.7],
            direction: 'alternate',
            loop: true,
            delay: window.anime.stagger(400),
            duration: 2800,
            easing: 'easeInOutSine',
        });
    };

    const imageExtensions = /\.(?:avif|bmp|gif|jpe?g|png|svg|webp)$/i;
    let imageDialog;
    let previewImage;
    let previewCounter;
    let previewPrevious;
    let previewNext;
    let previewGallery = [];
    let previewIndex = 0;

    const showPreviewImage = (index) => {
        previewIndex = index;
        previewImage.src = previewGallery[index];
        previewCounter.textContent = `${index + 1}/${previewGallery.length}`;
        previewPrevious.hidden = previewGallery.length < 2;
        previewNext.hidden = previewGallery.length < 2;
        previewPrevious.disabled = index === 0;
        previewNext.disabled = index === previewGallery.length - 1;
    };

    const openImagePreview = (urls, startIndex = 0) => {
        if (!imageDialog) {
            imageDialog = document.createElement('dialog');
            imageDialog.className = 'lens-image-preview';
            imageDialog.setAttribute('aria-label', 'Image preview');

            const frame = document.createElement('div');
            frame.className = 'lens-image-preview__frame';

            const close = document.createElement('button');
            close.className = 'lens-image-preview__close';
            close.type = 'button';
            close.setAttribute('aria-label', 'Close image preview');
            close.textContent = '×';
            close.addEventListener('click', () => imageDialog.close());

            previewPrevious = document.createElement('button');
            previewPrevious.className = 'lens-image-preview__nav is-previous';
            previewPrevious.type = 'button';
            previewPrevious.setAttribute('aria-label', 'Previous image');
            previewPrevious.textContent = '‹';
            previewPrevious.addEventListener('click', () => {
                if (previewIndex > 0) {
                    showPreviewImage(previewIndex - 1);
                }
            });

            previewNext = document.createElement('button');
            previewNext.className = 'lens-image-preview__nav is-next';
            previewNext.type = 'button';
            previewNext.setAttribute('aria-label', 'Next image');
            previewNext.textContent = '›';
            previewNext.addEventListener('click', () => {
                if (previewIndex < previewGallery.length - 1) {
                    showPreviewImage(previewIndex + 1);
                }
            });

            previewImage = document.createElement('img');
            previewImage.className = 'lens-image-preview__image';
            previewImage.alt = 'Image preview';

            previewCounter = document.createElement('span');
            previewCounter.className = 'lens-image-preview__counter';
            frame.append(close, previewPrevious, previewImage, previewNext, previewCounter);
            imageDialog.append(frame);
            imageDialog.addEventListener('click', (event) => {
                if (event.target === imageDialog) {
                    imageDialog.close();
                }
            });
            imageDialog.addEventListener('keydown', (event) => {
                if (event.key === 'ArrowLeft' && previewIndex > 0) {
                    event.preventDefault();
                    showPreviewImage(previewIndex - 1);
                } else if (event.key === 'ArrowRight' && previewIndex < previewGallery.length - 1) {
                    event.preventDefault();
                    showPreviewImage(previewIndex + 1);
                }
            });
            imageDialog.addEventListener('close', () => {
                previewImage.removeAttribute('src');
                previewGallery = [];
            });
            document.body.append(imageDialog);
        }

        previewGallery = urls;
        showPreviewImage(Math.max(0, Math.min(startIndex, previewGallery.length - 1)));
        imageDialog.showModal();
    };

    document.addEventListener('click', (event) => {
        if (!(event.target instanceof Element)) {
            return;
        }

        const galleryThumb = event.target.closest('[data-lens-gallery-image]');
        if (galleryThumb) {
            const root = galleryThumb.closest('.lens-file-gallery') ?? galleryThumb.parentElement;
            const gallery = Array.from(root?.querySelectorAll('[data-lens-gallery-image]') ?? [])
                .map((item) => item.getAttribute('data-lens-gallery-image'))
                .filter((value) => typeof value === 'string' && value !== '');
            const start = gallery.indexOf(galleryThumb.getAttribute('data-lens-gallery-image') ?? '');
            event.preventDefault();
            event.stopPropagation();
            openImagePreview(gallery.length ? gallery : [galleryThumb.getAttribute('data-lens-gallery-image')], start >= 0 ? start : 0);
            return;
        }

        const clickedPreview = event.target.closest(
            '.filepond--image-preview-wrapper, .filepond--image-preview',
        );
        const fileItem = event.target.closest('.filepond--item');
        const preview =
            clickedPreview ??
            fileItem?.querySelector(
                '.filepond--image-preview-wrapper, .filepond--image-preview',
            );
        const anchor =
            event.target.closest('a[href]') ??
            (clickedPreview
                ? fileItem?.querySelector('a.filepond--open-icon[href]')
                : null);

        if (anchor?.hasAttribute('download') || anchor?.matches('.filepond--download-icon')) {
            return;
        }

        let isImage = Boolean(
            anchor?.querySelector('img') ||
                (anchor?.matches('.filepond--open-icon') && preview),
        ) || Boolean(clickedPreview);
        let url = anchor?.href;
        if (!isImage) {
            try {
                const path = new URL(url, window.location.href).pathname;
                isImage = imageExtensions.test(path);
            } catch (_) {
                if (!preview) {
                    return;
                }
            }
        }
        if (!url && preview) {
            const image = preview.matches('img')
                ? preview
                : preview.querySelector('img');
            url = image?.currentSrc || image?.src;
        }
        if (!isImage) {
            return;
        }
        if (!url) {
            return;
        }

        const fileRoot = fileItem?.closest('.filepond--root');
        const gallery = Array.from(fileRoot?.querySelectorAll('.filepond--item') ?? [])
            .map((item) => {
                const itemPreview = item.querySelector(
                    '.filepond--image-preview-wrapper, .filepond--image-preview',
                );
                const itemImage = itemPreview?.matches('img')
                    ? itemPreview
                    : itemPreview?.querySelector('img');
                const itemUrl =
                    item.querySelector('a.filepond--open-icon[href]')?.href ||
                    itemImage?.currentSrc ||
                    itemImage?.src;

                if (!itemUrl) {
                    return null;
                }

                try {
                    const path = new URL(itemUrl, window.location.href).pathname;
                    return imageExtensions.test(path) || itemPreview
                        ? { item, url: itemUrl }
                        : null;
                } catch (_) {
                    return itemPreview ? { item, url: itemUrl } : null;
                }
            })
            .filter(Boolean);
        const selectedIndex = gallery.findIndex(({ item }) => item === fileItem);

        event.preventDefault();
        event.stopPropagation();
        openImagePreview(
            gallery.length ? gallery.map(({ url }) => url) : [url],
            selectedIndex >= 0 ? selectedIndex : 0,
        );
    }, true);

    const boot = () => {
        decorate();
        initAos();
        playSidebar();
        playLogin();
    };

    document.addEventListener('DOMContentLoaded', boot);
    document.addEventListener('livewire:navigated', () => {
        sidebarPlayed = false;
        boot();
    });
    document.addEventListener('livewire:init', () => {
        if (!window.Livewire) {
            return;
        }

        window.Livewire.hook('morphed', () => {
            decorate();
            initAos();
        });
    });
})();
