import React, { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react';
import { createRoot } from 'react-dom/client';
import { PrintineSemiRenderer } from '@printine/pod-editor/semi-renderer';
import '@printine/pod-editor/styles.css';
import { designData, fields, patch, imagePatch, objects } from './easy-fields.js';
import { emit, initialize, save, fail } from './bridge.js';
import { view } from './preview.js';
import { EasyPreviewState } from './easy-preview-state.js';
import { previewRenders, loadingBackground } from './easy-preview-views.js';
import { PreviewPager } from './preview-pager.js';
import { EasyPreviewLoading } from './easy-preview-loading.jsx';
import { originalPreviewBlob } from './original-preview.js';
import './style.css';

function Preview({ initial }) {
  const context = initial.context;
  const [snapshot, setSnapshot] = useState({ data: designData(context.designReference.design_data), version: 0 });
  const current = useRef(snapshot), renderer = useRef(null);
  const renders = useMemo(() => previewRenders(context), [context]);
  const [previews] = useState(() => new EasyPreviewState(context.previewViews.map(item => item.viewId),
    { originals: initial.galleryImages || [] }));
  const fieldList = useRef(fields(snapshot.data));
  const [renderIndex, setRenderIndex] = useState(0);
  const [fallback, setFallback] = useState(false);
  const [shown, setShown] = useState(null);
  const [renderError, setRenderError] = useState(false);
  const failed = useRef(false);
  const [assetUrls, setAssetUrls] = useState({});
  const assetReady = useCallback((source, url) => {
    setAssetUrls(previous => previous[source] === url ? previous : { ...previous, [source]: url });
  }, []);
  const pages = useRef(null), pager = useRef(null);
  const [, refresh] = useState(0);
  const selectedRender = useMemo(() => ({ ...view(renders[renderIndex]),
    id: JSON.stringify([snapshot.version, renderIndex]) }), [renders, renderIndex, snapshot.version]);
  const composing = previews.needsComposition(snapshot.version);
  const queue = useRef(Promise.resolve());
  function notifyReady() {
    const original = previews.originalSnapshot();
    if (original) emit('preview.original', { viewId: original.viewId });
    else if (previews.cached()) emit('preview.rendered', {}, previews.version);
  }
  function selectView(index) {
    if (index !== previews.index) setAssetUrls({});
    if (!previews.select(index)) return;
    const retry = failed.current;
    failed.current = false;
    setRenderIndex(index);
    setRenderError(false);
    refresh(value => value + 1);
    emit('preview.viewChanged', { index });
    notifyReady();
    if (!previews.cached() && retry) renderer.current?.refresh();
  }
  useLayoutEffect(() => {
    pager.current = new PreviewPager(pages.current, { count: renders.length,
      reducedMotion: window.matchMedia('(prefers-reduced-motion: reduce)').matches,
      onChange: selectView });
    return () => { pager.current.dispose(); pager.current = null; };
  }, []);
  useEffect(() => {
    emit('editor.fields', { fields: fieldList.current.map(({ object, config, ...field }) => field) });
    window.PrintineHost = {
      updateFields(message) {
        if (message.schemaVersion !== 1 || !previews.beginEdit(message.editVersion)) return;
        setShown(null);
        setRenderError(false);
        failed.current = false;
        refresh(value => value + 1);
        queue.current = queue.current.catch(() => {}).then(async () => {
          const field = fieldList.current.find(item => item.id === message.id);
          if (!field) throw new Error('forbidden');
          let changes;
          if (message.text !== undefined) {
            if (field.type !== 'text' || typeof message.text !== 'string' || message.text.length > field.maxLength ||
                field.choices.length && !field.choices.some(choice => choice.value === message.text)) throw new Error('forbidden');
            changes = { text: message.text };
          } else if (message.font !== undefined) {
            if (!field.fonts[message.font]) throw new Error('forbidden');
            changes = field.fonts[message.font].patch;
          } else if (message.color !== undefined) {
            if (!field.color || !/^#[a-f0-9]{6}$/i.test(message.color)) throw new Error('forbidden');
            changes = { fill: message.color };
          } else if (message.imageUrl !== undefined) {
            if (field.type !== 'image' || field.choices.length && !field.choices.some(choice => choice.value === message.imageUrl)) throw new Error('forbidden');
            const image = new Image(); image.crossOrigin = 'anonymous';
            image.src = message.imageUrl; await image.decode();
            changes = imagePatch(field.object, message.imageUrl, image.naturalWidth, image.naturalHeight);
            const option = field.choices.find(choice => choice.value === message.imageUrl);
            if (option) { changes.fullSizeSrc = option.fullSizeSrc || message.imageUrl;
              if (option.thumbnailScale !== undefined) changes.thumbnailScale = option.thumbnailScale; }
          } else throw new Error('forbidden');
          let data = current.current.data;
          const targets = Object.entries(data).flatMap(([area, state]) => objects(state.objects)
            .filter(object => area === field.area && object.id === field.id || field.config.syncKey && object.customConfig?.syncKey === field.config.syncKey)
            .map(object => ({ area, object })));
          if (field.type === 'text') for (const target of targets) {
            const fitted = await renderer.current.updateText(target.object, changes);
            if (!fitted) throw new Error('invalidResponse');
            data = patch(data, { ...field, area: target.area, id: target.object.id, config: {} }, fitted);
          } else data = patch(data, field, changes);
          const next = { data, version: message.editVersion }; current.current = next;
          setSnapshot(next);
        }).catch(fail);
      },
      changeView(index) {
        if (index === previews.index) selectView(index);
        pager.current?.select(index);
      },
      async save() {
        try {
          await queue.current;
          const ready = previews.snapshot();
          if (!ready || ready.version !== current.current.version) throw new Error('conflict');
          const data = current.current.data;
          const blob = ready.blob || await originalPreviewBlob(ready.url);
          if (ready.version !== current.current.version || ready.version !== previews.version) throw new Error('conflict');
          await save(data, blob, { viewId: ready.viewId }, ready.version);
        } catch (error) { emit('editor.error', { code: error.message, saveFailure: true }); }
      },
    };
    emit('preview.bridgeReady', { paging: true });
    emit('editor.ready');
    notifyReady();
    return () => { delete window.PrintineHost; previews.dispose(); };
  }, []);
  return <div className="easy-preview-stage">
    <PrintineSemiRenderer ref={renderer} render={selectedRender}
    enabled={composing}
    preloadDesignData={snapshot.data} onAssetReady={assetReady} designData={snapshot.data} colorMode="placement"
    style={{ position: 'absolute', inset: 0, width: '100%', height: '100%', visibility: 'hidden', pointerEvents: 'none' }} renderer={fallback ? 'pixi' : 'pixel-map'}
    onRendered={({ renderId, blob, url }) => {
      if (!previews.capture(renderId, blob)) return;
      setShown({ key: renderId, url });
      setRenderError(false);
      emit('preview.rendered', {}, previews.version);
    }}
    onError={error => {
      if (!fallback) setFallback(true);
      else {
        failed.current = true;
        setRenderError(true);
        if (previews.snapshot()) emit('preview.error');
        else fail(error);
      }
    }} />
    <div ref={pages} className="easy-preview-pages" aria-label="Product images">
      {renders.map((render, index) => {
        const url = previews.peek(index)?.url ||
          (shown?.key === JSON.stringify([previews.version, index]) ? shown.url : null) ||
          (!previews.edited ? previews.original(index)?.url : null);
        return <div className="easy-preview-page" key={context.previewViews[index].viewId}
          role="group" aria-label={`${index + 1} / ${renders.length}`} aria-hidden={index !== renderIndex}>
          {url && <img className="easy-preview-image" src={url} alt="" draggable={false}
            loading={index === renderIndex ? 'eager' : 'lazy'} />}
          {!url && previews.edited && !(renderError && index === renderIndex) &&
            <EasyPreviewLoading image={loadingBackground(render, context.basePlate, assetUrls)}
              label={snapshot.version === previews.version ? 'Rendering preview' : 'Preparing preview'} />}
        </div>;
      })}
    </div>
  </div>;
}
initialize('easy_customize').then(initial => {
  document.documentElement.classList.add('easy-preview');
  createRoot(document.getElementById('root')).render(<Preview initial={initial} />);
}).catch(fail);
