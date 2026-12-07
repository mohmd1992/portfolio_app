{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  // Full CanvasKit does its own text segmentation, so the engine never
  // touches the deprecated Intl.v8BreakIterator (Lighthouse Best Practices).
  // About 0.7 MB more to download than the Chromium-only variant.
  config: { canvasKitVariant: "full" },
  serviceWorkerSettings: {
    serviceWorkerVersion: {{flutter_service_worker_version}},
  },
});
