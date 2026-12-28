// Compiles a dart2wasm-generated main module from `source` which can then
// be instantiated via the `instantiate` method.
//
// `source` needs to be a `Response` object (or promise thereof) e.g. created
// via the `fetch()` JS API.
export async function compileStreaming(source) {
  const builtins = {builtins: ['js-string']};
  return new CompiledApp(
      await WebAssembly.compileStreaming(source, builtins), builtins);
}

// Compiles a dart2wasm-generated wasm module from `bytes` which is then
// instantiable via the `instantiate` method.
export async function compile(bytes) {
  const builtins = {builtins: ['js-string']};
  return new CompiledApp(await WebAssembly.compile(bytes, builtins), builtins);
}

class CompiledApp {
  constructor(module, builtins) {
    this.module = module;
    this.builtins = builtins;
  }

  // The second argument is an options object containing:
  // `loadDeferredModules` is a JS function that takes an array of module names
  //   matching wasm files produced by the dart2wasm compiler. It also takes a
  //   callback that should be invoked for each loaded module with 2 arguments:
  //   (1) the module name, (2) the loaded module in a format supported by
  //   `WebAssembly.compile` or `WebAssembly.compileStreaming`. The callback
  //   returns a Promise that resolves when the module is instantiated.
  //   loadDeferredModules should return a Promise that resolves when all the
  //   modules have been loaded and the callback promises have resolved.
  // `loadDeferredId` is a JS function that takes load ID produced by the
  //   compiler when the `use-load-ids` option is passed. Each load ID maps to
  //   one or more wasm files as specified in the emitted JSON file. It also
  //   takes a callback that should be invoked for each loaded module with 2
  //   arguments: (1) the module name, (2) the loaded module in a format
  //   supported by `WebAssembly.compile` or `WebAssembly.compileStreaming`.
  //   The callback returns a Promise that resolves when the module is
  //   instantiated.
  //   loadDeferredId should return a Promise that resolves when all the
  //   modules have been loaded and the callback promises have resolved.
  async instantiate(additionalImports, {loadDeferredModules, loadDeferredId} = {}) {
    let dartInstance;

    // Prints to the console
    function printToConsole(value) {
      if (typeof dartPrint == "function") {
        dartPrint(value);
        return;
      }
      if (typeof console == "object" && typeof console.log != "undefined") {
        console.log(value);
        return;
      }
      if (typeof print == "function") {
        print(value);
        return;
      }

      throw "Unable to print message: " + value;
    }

    // A special symbol attached to functions that wrap Dart functions.
    const jsWrappedDartFunctionSymbol = Symbol("JSWrappedDartFunction");

    function finalizeWrapper(dartFunction, wrapped) {
      wrapped.dartFunction = dartFunction;
      wrapped[jsWrappedDartFunctionSymbol] = true;
      return wrapped;
    }

    // Imports
    const dart2wasm = {
            AB: x0 => new Int16Array(x0),
      AC: (o, start, length) => new Uint8Array(o.buffer, o.byteOffset + start, length),
      AD: o => {
        if (o === null || o === undefined) return 0;
        if (typeof(o) === 'string') return 1;
        return 2;
      },
      AE: x0 => globalThis.parseFloat(x0),
      AF: x0 => x0.touches,
      AG: (x0,x1) => x0.segment(x1),
      AH: x0 => x0.selectionEnd,
      AI: x0 => x0.disabled,
      AJ: (x0,x1) => x0.createObjectURL(x1),
      AK: (x0,x1) => x0.call(x1),
      AL: (x0,x1,x2) => x0.sqlite3_column_name(x1,x2),
      AM: x0 => ({create: x0}),
      AN: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      AO: (x0,x1,x2,x3) => x0.replaceState(x1,x2,x3),
      B: s => printToConsole(s),
      BB: x0 => new Uint16Array(x0),
      BC: (o, start, length) => new Int8Array(o.buffer, o.byteOffset + start, length),
      BD: x0 => x0.tabIndex,
      BE: (x0,x1) => x0.getComputedStyle(x1),
      BF: x0 => x0.pressure,
      BG: x0 => x0.index,
      BH: x0 => x0.value,
      BI: (x0,x1) => { x0.min = x1 },
      BJ: x0 => x0.URL,
      BK: x0 => x0.locks,
      BL: (x0,x1,x2) => x0.sqlite3_column_blob(x1,x2),
      BM: (x0,x1,x2) => x0.getFileHandle(x1,x2),
      BN: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      BO: x0 => x0.history,
      C: Function.prototype.call.bind(Number.prototype.toString),
      CB: x0 => new Int32Array(x0),
      CC: (x0,x1) => x0.querySelector(x1),
      CD: (x0,x1) => x0.contains(x1),
      CE: x0 => x0.documentElement,
      CF: x0 => x0.tiltY,
      CG: x0 => x0.next(),
      CH: x0 => x0.selectionDirection,
      CI: (x0,x1) => { x0.max = x1 },
      CJ: x0 => new Blob(x0),
      CK: () => globalThis.navigator,
      CL: (x0,x1,x2) => x0.sqlite3_column_bytes(x1,x2),
      CM: x0 => ({create: x0}),
      CN: (x0,x1) => x0.getBigInt64(x1),
      CO: x0 => x0.href,
      D: Function.prototype.call.bind(BigInt.prototype.toString),
      DB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI32ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      DC: (x0,x1) => x0.item(x1),
      DD: x0 => x0.activeElement,
      DE: x0 => x0.computedStyleMap(),
      DF: x0 => x0.tiltX,
      DG: x0 => x0.value,
      DH: x0 => x0.selectionStart,
      DI: (x0,x1) => { x0.disabled = x1 },
      DJ: (x0,x1,x2,x3,x4) => ({type: x0,data: x1,premultiplyAlpha: x2,colorSpaceConversion: x3,preferAnimation: x4}),
      DK: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      DL: (x0,x1,x2) => x0.sqlite3_column_text(x1,x2),
      DM: (x0,x1,x2) => x0.getDirectoryHandle(x1,x2),
      DN: (x0,x1) => x0.getInt32(x1),
      DO: x0 => x0.location,
      E: (exn) => {
        let stackString = exn.toString();
        let frames = stackString.split('\n');
        let drop = 4;
        if (frames[0].startsWith('Error')) {
            drop += 1;
        }
        return frames.slice(drop).join('\n');
      },
      EB: x0 => new Uint32Array(x0),
      EC: x0 => x0.length,
      ED: x0 => x0.parentNode,
      EE: (x0,x1) => x0.get(x1),
      EF: x0 => x0.pointerType,
      EG: x0 => x0.done,
      EH: x0 => x0.selectionEnd,
      EI: (x0,x1) => { x0.scrollLeft = x1 },
      EJ: x0 => new window.ImageDecoder(x0),
      EK: (x0,x1) => x0.postMessage(x1),
      EL: (x0,x1,x2) => x0.sqlite3_column_double(x1,x2),
      EM: (x0,x1) => new URL(x0,x1),
      EN: (x0,x1) => x0.read(x1),
      EO: (x0,x1) => x0.removeItem(x1),
      F: () => new Error().stack,
      FB: x0 => new Float32Array(x0),
      FC: (x0,x1) => x0.querySelectorAll(x1),
      FD: x0 => x0.tagName,
      FE: (o, p) => p in o,
      FF: x0 => x0.pointerId,
      FG: (o, m, a) => o[m].apply(o, a),
      FH: x0 => x0.keyCode,
      FI: (x0,x1) => { x0.spellcheck = x1 },
      FJ: x0 => x0.name,
      FK: x0 => x0.close(),
      FL: x0 => globalThis.Number(x0),
      FM: x0 => x0.pathname,
      FN: (x0,x1,x2) => x0.read(x1,x2),
      FO: (x0,x1,x2) => x0.setItem(x1,x2),
      G: s => JSON.stringify(s),
      GB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmF32ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      GC: (x0,x1) => x0.getAttribute(x1),
      GD: x0 => x0.target,
      GE: (x0,x1) => { x0.textContent = x1 },
      GF: x0 => x0.getCoalescedEvents(),
      GG: x0 => x0.iterator,
      GH: (x0,x1) => x0.scrollIntoView(x1),
      GI: (x0,x1) => { x0.disabled = x1 },
      GJ: x0 => x0.repetitionCount,
      GK: (x0,x1) => ({i: x0,p: x1}),
      GL: (x0,x1,x2) => x0.sqlite3_column_int64(x1,x2),
      GM: x0 => x0.getDirectory(),
      GN: x0 => x0.flush(),
      GO: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      H: Function.prototype.call.bind(Number.prototype.toString),
      HB: x0 => new Float64Array(x0),
      HC: x0 => x0.remove(),
      HD: x0 => x0.clientY,
      HE: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      HF: (x0,x1) => x0.getModifierState(x1),
      HG: () => globalThis.Symbol,
      HH: x0 => x0.multiViewEnabled,
      HI: (x0,x1) => x0.getRandomValues(x1),
      HJ: x0 => x0.frameCount,
      HK: (x0,x1) => ({c: x0,r: x1}),
      HL: (x0,x1,x2) => x0.sqlite3_column_type(x1,x2),
      HM: x0 => x0.storage,
      HN: () => globalThis.WebAssembly,
      HO: x0 => x0.close(),
      I: Function.prototype.call.bind(String.prototype.indexOf),
      IB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmF64ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      IC: (x0,x1) => x0.appendChild(x1),
      ID: x0 => x0.clientX,
      IE: x0 => x0.matches,
      IF: s => s.trimLeft(),
      IG: (x0,x1) => new Intl.Segmenter(x0,x1),
      IH: (x0,x1) => x0.replaceWith(x1),
      II: () => globalThis.crypto,
      IJ: x0 => x0.selectedTrack,
      IK: (x0,x1) => { x0.onmessage = x1 },
      IL: (x0,x1) => x0.sqlite3_column_count(x1),
      IM: () => globalThis.navigator,
      IN: x0 => x0.href,
      IO: (x0,x1) => { x0.onmessage = x1 },
      J: (s, p, i) => s.lastIndexOf(p, i),
      JB: x0 => new ArrayBuffer(x0),
      JC: (x0,x1) => x0.append(x1),
      JD: (x0,x1,x2) => x0.setAttribute(x1,x2),
      JE: (x0,x1) => x0.matchMedia(x1),
      JF: (x0,x1) => x0[x1],
      JG: x0 => x0.Segmenter,
      JH: (x0,x1) => { x0.type = x1 },
      JI: l => new DataView(new ArrayBuffer(l)),
      JJ: x0 => x0.completed,
      JK: (o, a) => o == a,
      JL: (x0,x1) => x0.sqlite3_last_insert_rowid(x1),
      JM: (x0,x1) => globalThis.fetch(x0,x1),
      JN: (x0,x1) => x0.openCursor(x1),
      JO: (x0,x1) => x0.transferFromImageBitmap(x1),
      K: (exn) => {
        if (exn instanceof Error) {
          return exn.stack;
        } else {
          return null;
        }
      },
      KB: (x0,x1,x2) => new Uint8Array(x0,x1,x2),
      KC: (x0,x1,x2,x3) => x0.setProperty(x1,x2,x3),
      KD: x0 => x0.getBoundingClientRect(),
      KE: x0 => x0.matches,
      KF: x0 => x0.index,
      KG: x0 => x0.buffer,
      KH: (x0,x1) => { x0.className = x1 },
      KI: (a, i) => a.splice(i, 1),
      KJ: x0 => x0.ready,
      KK: x0 => x0.r,
      KL: (x0,x1) => x0.sqlite3_close_v2(x1),
      KM: (x0,x1) => x0.sqlite3session_delete(x1),
      KN: x0 => x0.arrayBuffer(),
      KO: (x0,x1) => x0.getContext(x1),
      L: o => o === undefined,
      LB: (x0,x1,x2) => new DataView(x0,x1,x2),
      LC: x0 => x0.style,
      LD: (ms, c) =>
      setTimeout(() => dartInstance.exports.$invokeCallback(c),ms),
      LE: o => typeof o === 'function' && o[jsWrappedDartFunctionSymbol] === true,
      LF: s => s.toUpperCase(),
      LG: x0 => x0.wasmMemory,
      LH: (x0,x1) => { x0.tabIndex = x1 },
      LI: (a, l) => a.length = l,
      LJ: x0 => x0.tracks,
      LK: x0 => x0.c,
      LL: (x0,x1,x2,x3,x4,x5,x6) => x0.dart_sqlite3_create_function_v2(x1,x2,x3,x4,x5,x6),
      LM: (x0,x1,x2,x3) => x0.register(x1,x2,x3),
      LN: () => globalThis.Blob,
      LO: (x0,x1) => { x0.height = x1 },
      M: o => String(o),
      MB: (o, p) => o[p],
      MC: x0 => x0.debugShowSemanticsNodes,
      MD: s => new Date(s * 1000).getTimezoneOffset() * 60,
      ME: f => f.dartFunction,
      MF: x0 => x0.pop(),
      MG: () => globalThis.window._flutter_skwasmInstance,
      MH: (x0,x1) => { x0.name = x1 },
      MI: a => a.pop(),
      MJ: x0 => x0.close(),
      MK: x0 => x0.p,
      ML: (x0,x1,x2,x3) => x0.sqlite3_result_error(x1,x2,x3),
      MM: (x0,x1) => x0.unregister(x1),
      MN: x0 => x0.value,
      MO: (x0,x1) => { x0.width = x1 },
      N: (c) =>
      queueMicrotask(() => dartInstance.exports.$invokeCallback(c)),
      NB: (o) => new DataView(o.buffer, o.byteOffset, o.byteLength),
      NC: o => o,
      ND: Date.now,
      NE: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      NF: x0 => x0.flags,
      NG: () => new TextDecoder(),
      NH: (x0,x1) => { x0.placeholder = x1 },
      NI: (map, o, v) => map.set(o, v),
      NJ: (x0,x1) => ({frameIndex: x0,completeFramesOnly: x1}),
      NK: x0 => x0.i,
      NL: (x0,x1,x2) => x0.sqlite3_result_subtype(x1,x2),
      NM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      NN: x0 => x0.key,
      NO: x0 => x0.height,
      O: (x0,x1) => x0.didCreateEngineInitializer(x1),
      OB: Function.prototype.call.bind(Object.getOwnPropertyDescriptor(DataView.prototype, 'byteLength').get),
      OC: o => {
        if (o === undefined || o === null) return 0;
        if (typeof o === 'boolean') return 1;
        return 2;
      },
      OD: (handle) => clearTimeout(handle),
      OE: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      OF: (a, s) => a.join(s),
      OG: (d, digits) => d.toFixed(digits),
      OH: (x0,x1) => { x0.autocomplete = x1 },
      OI: (map, o) => map.get(o),
      OJ: (x0,x1) => x0.decode(x1),
      OK: x0 => x0.port1,
      OL: (x0,x1,x2,x3,x4) => x0.sqlite3_result_blob64(x1,x2,x3,x4),
      OM: x0 => new FinalizationRegistry(x0),
      ON: x0 => x0.continue(),
      OO: x0 => x0.width,
      P: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      PB: o => o.byteOffset,
      PC: (x0,x1) => x0.warn(x1),
      PD: (x0,x1) => x0.closest(x1),
      PE: (p, s, f) => p.then(s, (e) => f(e, e === undefined)),
      PF: (x0,x1) => x0.error(x1),
      PG: x0 => x0.maxHeight,
      PH: (x0,x1) => { x0.name = x1 },
      PI: () => new WeakMap(),
      PJ: x0 => x0.displayHeight,
      PK: (x0,x1,x2) => x0.transaction(x1,x2),
      PL: (x0,x1,x2,x3,x4) => x0.sqlite3_result_text(x1,x2,x3,x4),
      PM: () => globalThis.FinalizationRegistry,
      PN: x0 => x0.error,
      PO: x0 => x0.rasterEndMilliseconds,
      Q: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      QB: o => o.buffer,
      QC: x0 => x0.console,
      QD: x0 => x0.bottom,
      QE: (o, i) => o[i],
      QF: () => globalThis.console,
      QG: x0 => x0.maxWidth,
      QH: (x0,x1) => { x0.placeholder = x1 },
      QI: x0 => new WeakRef(x0),
      QJ: x0 => x0.displayWidth,
      QK: x0 => x0.close(),
      QL: (x0,x1,x2) => x0.sqlite3_result_double(x1,x2),
      QM: (x0,x1) => x0.sqlite3changeset_finalize(x1),
      QN: x0 => x0.result,
      QO: x0 => x0.rasterStartMilliseconds,
      R: (x0,x1) => ({initializeEngine: x0,autoStart: x1}),
      RB: Function.prototype.call.bind(DataView.prototype.getUint8),
      RC: () => globalThis.window,
      RD: x0 => x0.top,
      RE: o => o.length,
      RF: s => s.trimRight(),
      RG: x0 => x0.minHeight,
      RH: (x0,x1) => { x0.action = x1 },
      RI: x0 => x0.deref(),
      RJ: x0 => x0.duration,
      RK: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      RL: (x0,x1,x2) => x0.sqlite3_result_int64(x1,x2),
      RM: x0 => x0.exports,
      RN: (x0,x1) => globalThis.IDBKeyRange.bound(x0,x1),
      RO: x0 => x0.imageBitmaps,
      S: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      SB: (b, o) => new DataView(b, o),
      SC: (o, c) => o instanceof c,
      SD: x0 => x0.right,
      SE: o => {
        if (o === undefined) return 1;
        var type = typeof o;
        if (type === 'boolean') return 2;
        if (type === 'number') return 3;
        if (type === 'string') return 4;
        if (o instanceof Array) return 5;
        if (ArrayBuffer.isView(o)) {
          if (o instanceof Int8Array) return 6;
          if (o instanceof Uint8Array) return 7;
          if (o instanceof Uint8ClampedArray) return 8;
          if (o instanceof Int16Array) return 9;
          if (o instanceof Uint16Array) return 10;
          if (o instanceof Int32Array) return 11;
          if (o instanceof Uint32Array) return 12;
          if (o instanceof Float32Array) return 13;
          if (o instanceof Float64Array) return 14;
          if (o instanceof DataView) return 15;
        }
        if (o instanceof ArrayBuffer) return 16;
        // Feature check for `SharedArrayBuffer` before doing a type-check.
        if (globalThis.SharedArrayBuffer !== undefined &&
            o instanceof SharedArrayBuffer) {
            return 17;
        }
        if (o instanceof Promise) return 18;
        return 19;
      },
      SF: x0 => x0.blur(),
      SG: x0 => x0.minWidth,
      SH: (x0,x1) => { x0.method = x1 },
      SI: () => globalThis.WeakRef,
      SJ: x0 => x0.image,
      SK: () => globalThis.Promise.resolve(),
      SL: (x0,x1) => x0.sqlite3_result_null(x1),
      SM: x0 => x0.call(),
      SN: x0 => x0.length,
      SO: x0 => x0.canvasKitMaximumSurfaces,
      T: x0 => new Promise(x0),
      TB: (b, o, l) => new DataView(b, o, l),
      TC: (x0,x1) => x0.exec(x1),
      TD: x0 => x0.left,
      TE: x0 => x0.language,
      TF: x0 => x0.button,
      TG: x0 => x0.debugSkipFontRetryDelay,
      TH: (x0,x1) => { x0.noValidate = x1 },
      TI: (o, offsetInBytes, lengthInBytes) => {
        var dst = new ArrayBuffer(lengthInBytes);
        new Uint8Array(dst).set(new Uint8Array(o, offsetInBytes, lengthInBytes));
        return new DataView(dst);
      },
      TJ: () => globalThis.window.ImageDecoder,
      TK: (x0,x1) => x0.then(x1),
      TL: (x0,x1) => x0.sqlite3_value_blob(x1),
      TM: x0 => x0.instance,
      TN: (x0,x1) => x0.get(x1),
      TO: x0 => x0.hostElement,
      U: (x0,x1,x2) => x0.call(x1,x2),
      UB: Function.prototype.call.bind(DataView.prototype.getFloat64),
      UC: x0 => x0.length,
      UD: x0 => x0.clientY,
      UE: (x0,x1,x2,x3) => x0.register(x1,x2,x3),
      UF: x0 => x0.innerHeight,
      UG: x0 => x0.status,
      UH: (x0,x1) => x0.removeAttribute(x1),
      UI: (a, s, e) => a.slice(s, e),
      UJ: (d, f) => d.toExponential(f),
      UK: x0 => x0.abort(),
      UL: (x0,x1) => x0.sqlite3_value_bytes(x1),
      UM: (x0,x1,x2) => x0.instantiateStreaming(x1,x2),
      UN: (x0,x1) => x0.index(x1),
      UO: x0 => x0.location,
      V: (constructor, args) => {
        const factoryFunction = constructor.bind.apply(
            constructor, [null, ...args]);
        return new factoryFunction();
      },
      VB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Float64Array) return 1;
        return 2;
      },
      VC: (x0,x1) => { x0.lastIndex = x1 },
      VD: x0 => x0.clientX,
      VE: () => globalThis.window.FinalizationRegistry,
      VF: x0 => x0.innerWidth,
      VG: (x0,x1,x2) => x0.set(x1,x2),
      VH: x0 => x0.isConnected,
      VI: (o, p) => p in o,
      VJ: () => new Array(),
      VK: x0 => x0.commit(),
      VL: (x0,x1) => x0.sqlite3_value_text(x1),
      VM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      VN: x0 => x0.openKeyCursor(),
      VO: (x0,x1) => x0.getModifierState(x1),
      W: x0 => new Array(x0),
      WB: Function.prototype.call.bind(DataView.prototype.setFloat64),
      WC: (s, m) => {
        try {
          return new RegExp(s, m);
        } catch (e) {
          return String(e);
        }
      },
      WD: x0 => x0.changedTouches,
      WE: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      WF: x0 => x0.height,
      WG: x0 => x0.arrayBuffer(),
      WH: x0 => x0.click(),
      WI: x0 => x0.groups,
      WJ: (x0,x1) => new WebSocket(x0,x1),
      WK: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      WL: (x0,x1) => x0.sqlite3_value_double(x1),
      WM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      WN: x0 => x0.primaryKey,
      WO: x0 => x0.metaKey,
      X: o => [o],
      XB: (t, s) => t.set(s),
      XC: o => o instanceof RegExp,
      XD: x0 => x0.offsetY,
      XE: x0 => new window.FinalizationRegistry(x0),
      XF: x0 => x0.width,
      XG: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof ArrayBuffer) return 1;
        if (globalThis.SharedArrayBuffer !== undefined &&
            o instanceof SharedArrayBuffer) {
          return 2;
        }
        return 3;
      },
      XH: (x0,x1) => x0.getElementsByClassName(x1),
      XI: x0 => x0.abort(),
      XJ: x0 => x0.reason,
      XK: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      XL: (x0,x1) => x0.sqlite3_value_int64(x1),
      XM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3,x4) { return wasmFunction(f,arguments.length,x0,x1,x2,x3,x4) }),
      XN: (x0,x1,x2) => x0.open(x1,x2),
      XO: x0 => x0.altKey,
      Y: (o0, o1) => [o0, o1],
      YB: Function.prototype.call.bind(DataView.prototype.setFloat32),
      YC: (string, times) => string.repeat(times),
      YD: x0 => x0.offsetX,
      YE: (x0,x1) => x0.unregister(x1),
      YF: x0 => x0.clientHeight,
      YG: (x0,x1) => x0.fetch(x1),
      YH: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmF32ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      YI: () => new AbortController(),
      YJ: x0 => x0.code,
      YK: (x0,x1) => { x0.onerror = x1 },
      YL: (x0,x1) => x0.sqlite3_value_type(x1),
      YM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      YN: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      YO: x0 => x0.ctrlKey,
      Z: (o0, o1, o2) => [o0, o1, o2],
      ZB: Function.prototype.call.bind(DataView.prototype.getFloat32),
      ZC: x0 => x0.dotAll,
      ZD: x0 => x0.type,
      ZE: (x0,x1) => x0.contains(x1),
      ZF: x0 => x0.clientWidth,
      ZG: x0 => x0.fontFallbackBaseUrl,
      ZH: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmF64ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      ZI: (x0,x1,x2,x3,x4,x5) => ({method: x0,headers: x1,body: x2,credentials: x3,redirect: x4,signal: x5}),
      ZJ: (x0,x1,x2,x3) => x0.addEventListener(x1,x2,x3),
      ZK: x0 => new DOMException(x0),
      ZL: (x0,x1,x2) => x0.sqlite3_extended_result_codes(x1,x2),
      ZM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      ZN: (x0,x1) => { x0.onupgradeneeded = x1 },
      ZO: x0 => x0.isComposing,
      a: (o0, o1, o2, o3) => [o0, o1, o2, o3],
      aB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Float32Array) return 1;
        return 2;
      },
      aC: x0 => x0.unicode,
      aD: x0 => x0.maxTouchPoints,
      aE: (s) => +s,
      aF: (x0,x1) => { x0.content = x1 },
      aG: (x0,x1,x2,x3) => x0.pushState(x1,x2,x3),
      aH: (x0,x1) => x0.dispatchEvent(x1),
      aI: (x0,x1) => globalThis.fetch(x0,x1),
      aJ: (x0,x1,x2,x3) => x0.removeEventListener(x1,x2,x3),
      aK: x0 => x0.error,
      aL: (x0,x1,x2,x3,x4) => x0.sqlite3_open_v2(x1,x2,x3,x4),
      aM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      aN: x0 => ({autoIncrement: x0}),
      aO: x0 => x0.code,
      b: (x0,x1,x2) => { x0[x1] = x2 },
      bB: Function.prototype.call.bind(DataView.prototype.getUint32),
      bC: x0 => x0.ignoreCase,
      bD: x0 => x0.platform,
      bE: s => {
        if (!/^\s*[+-]?(?:Infinity|NaN|(?:\.\d+|\d+(?:\.\d*)?)(?:[eE][+-]?\d+)?)\s*$/.test(s)) {
          return NaN;
        }
        return parseFloat(s);
      },
      bF: (x0,x1) => { x0.name = x1 },
      bG: x0 => x0.history,
      bH: (x0,x1) => x0.createEvent(x1),
      bI: (x0,x1) => x0.get(x1),
      bJ: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      bK: (x0,x1) => { x0.onabort = x1 },
      bL: x0 => x0.sqlite3_initialize(),
      bM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      bN: (x0,x1,x2) => x0.createObjectStore(x1,x2),
      bO: x0 => x0.repeat,
      c: o => o,
      cB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Uint32Array) return 1;
        return 2;
      },
      cC: x0 => x0.multiline,
      cD: x0 => x0.body,
      cE: s => s.trim(),
      cF: x0 => x0.head,
      cG: x0 => x0.search,
      cH: (x0,x1,x2,x3) => x0.initEvent(x1,x2,x3),
      cI: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      cJ: (o, t) => typeof o === t,
      cK: (x0,x1) => { x0.oncomplete = x1 },
      cL: (x0,x1,x2,x3) => x0.dart_sqlite3_register_vfs(x1,x2,x3),
      cM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      cN: x0 => ({unique: x0}),
      cO: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      d: (o, p) => o[p],
      dB: Function.prototype.call.bind(DataView.prototype.getInt32),
      dC: (string, token) => string.split(token),
      dD: () => globalThis.document,
      dE: x0 => x0.classList,
      dF: (x0,x1) => x0.removeChild(x1),
      dG: x0 => x0.location,
      dH: x0 => x0.readText(),
      dI: (x0,x1) => x0.forEach(x1),
      dJ: x0 => x0.data,
      dK: (x0,x1) => x0.objectStore(x1),
      dL: (x0,x1) => globalThis.Atomics.load(x0,x1),
      dM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      dN: (x0,x1,x2,x3) => x0.createIndex(x1,x2,x3),
      dO: x0 => x0.userAgent,
      e: () => globalThis,
      eB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Int32Array) return 1;
        return 2;
      },
      eC: o => o instanceof Array,
      eD: (x0,x1,x2) => x0.addEventListener(x1,x2),
      eE: x0 => x0.preventDefault(),
      eF: x0 => x0.firstChild,
      eG: x0 => x0.pathname,
      eH: x0 => x0.clipboard,
      eI: x0 => x0.name,
      eJ: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      eK: (x0,x1) => x0.sqlite3_get_autocommit(x1),
      eL: (x0,x1,x2) => globalThis.Atomics.wait(x0,x1,x2),
      eM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      eN: (x0,x1) => x0.createObjectStore(x1),
      eO: x0 => x0.navigator,
      f: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      fB: o => o instanceof Uint16Array,
      fC: (a, i) => a[i],
      fD: x0 => x0.hasFocus(),
      fE: x0 => x0.parent,
      fF: x0 => x0.viewConstraints,
      fG: (x0,x1,x2,x3) => x0.replaceState(x1,x2,x3),
      fH: (x0,x1) => x0.writeText(x1),
      fI: x0 => x0.statusText,
      fJ: (x0,x1,x2) => x0.close(x1,x2),
      fK: (x0,x1) => x0.sqlite3_finalize(x1),
      fL: (x0,x1,x2) => globalThis.Atomics.notify(x0,x1,x2),
      fM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      fN: x0 => x0.oldVersion,
      fO: (x0,x1,x2,x3) => x0.open(x1,x2,x3),
      g: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      gB: Function.prototype.call.bind(DataView.prototype.getUint16),
      gC: a => a.length,
      gD: x0 => x0.relatedTarget,
      gE: x0 => x0.timeStamp,
      gF: x0 => x0.hostElement,
      gG: o => {
        const proto = Object.getPrototypeOf(o);
        return proto === Object.prototype || proto === null;
      },
      gH: x0 => x0.unlock(),
      gI: x0 => x0.url,
      gJ: (x0,x1) => x0.close(x1),
      gK: (x0,x1) => x0.sqlite3_reset(x1),
      gL: (x0,x1,x2) => globalThis.Atomics.store(x0,x1,x2),
      gM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      gN: () => globalThis.indexedDB,
      gO: (x0,x1) => x0.key(x1),
      h: (x0,x1) => ({addView: x0,removeView: x1}),
      hB: o => o instanceof Int16Array,
      hC: (x0,x1) => x0.test(x1),
      hD: x0 => x0.shiftKey,
      hE: (x0,x1) => x0.hasAttribute(x1),
      hF: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      hG: o => Object.keys(o),
      hH: (x0,x1) => x0.lock(x1),
      hI: x0 => x0.status,
      hJ: x0 => x0.close(),
      hK: x0 => x0.buffer,
      hL: (x0,x1,x2) => x0.setInt32(x1,x2),
      hM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      hN: (x0,x1) => ({name: x0,length: x1}),
      hO: x0 => x0.length,
      i: (l, r) => l === r,
      iB: Function.prototype.call.bind(DataView.prototype.getInt16),
      iC: x0 => x0.userAgent,
      iD: (decoder, codeUnits) => decoder.decode(codeUnits),
      iE: x0 => x0.buttons,
      iF: x0 => ({runApp: x0}),
      iG: x0 => x0.state,
      iH: x0 => x0.orientation,
      iI: x0 => x0.getReader(),
      iJ: (x0,x1) => x0.send(x1),
      iK: (x0,x1) => x0.sqlite3_errstr(x1),
      iL: (x0,x1,x2) => x0.setBigInt64(x1,x2),
      iM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      iN: (x0,x1) => x0.update(x1),
      iO: x0 => x0.length,
      j: x0 => x0.random(),
      jB: o => o instanceof Uint8ClampedArray,
      jC: x0 => x0.navigator,
      jD: () => new TextDecoder("utf-8", {fatal: true}),
      jE: x0 => x0.ctrlKey,
      jF: () => typeof dartUseDateNowForTicks !== "undefined",
      jG: x0 => x0.hash,
      jH: (x0,x1) => x0.querySelector(x1),
      jI: x0 => x0.read(),
      jJ: x0 => x0.readyState,
      jK: (x0,x1) => x0.sqlite3_errmsg(x1),
      jL: x0 => new Worker(x0),
      jM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      jN: x0 => x0.name,
      jO: x0 => x0.getReader(),
      k: o => o,
      kB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Uint8Array) return 1;
        return 2;
      },
      kC: Function.prototype.call.bind(String.prototype.toLowerCase),
      kD: () => new TextDecoder("utf-8", {fatal: false}),
      kE: x0 => x0.y,
      kF: () => Date.now(),
      kG: x0 => x0.state,
      kH: (x0,x1) => { x0.title = x1 },
      kI: x0 => x0.value,
      kJ: (x0,x1) => { x0.binaryType = x1 },
      kK: (x0,x1) => x0.sqlite3_error_offset(x1),
      kL: (x0,x1,x2) => new DataView(x0,x1,x2),
      kM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      kN: x0 => globalThis.IDBKeyRange.only(x0),
      kO: x0 => x0.value,
      l: o => {
        if (o === undefined || o === null) return 0;
        if (typeof o === 'number') return 1;
        return 2;
      },
      lB: Function.prototype.call.bind(DataView.prototype.setInt32),
      lC: Object.is,
      lD: (a, i, v) => a[i] = v,
      lE: x0 => x0.x,
      lF: () => 1000 * performance.now(),
      lG: (x0,x1) => x0.go(x1),
      lH: (x0,x1) => x0.vibrate(x1),
      lI: x0 => x0.done,
      lJ: (a, l) => a.length = l,
      lK: (x0,x1) => x0.sqlite3_extended_errcode(x1),
      lL: () => globalThis.Uint8Array,
      lM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      lN: (x0,x1,x2) => x0.put(x1,x2),
      lO: x0 => x0.done,
      m: () => globalThis.Math,
      mB: Function.prototype.call.bind(DataView.prototype.setUint32),
      mC: x0 => x0.vendor,
      mD: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI8ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      mE: x0 => x0.scrollTop,
      mF: (x0,x1) => x0.requestAnimationFrame(x1),
      mG: x0 => x0.parentElement,
      mH: x0 => x0.content,
      mI: x0 => x0.cancel(),
      mJ: () => new MessageChannel(),
      mK: (x0,x1) => x0.sqlite3_step(x1),
      mL: x0 => x0.communicationBuffer,
      mM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      mN: (x0,x1) => x0.getKey(x1),
      mO: x0 => x0.read(),
      n: (x0,x1) => x0.prepend(x1),
      nB: Function.prototype.call.bind(DataView.prototype.setInt16),
      nC: (x0,x1) => x0.createTextNode(x1),
      nD: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI32ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      nE: x0 => x0.offsetTop,
      nF: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      nG: (x0,x1) => x0.querySelectorAll(x1),
      nH: x0 => x0.document,
      nI: x0 => x0.body,
      nJ: x0 => new BroadcastChannel(x0),
      nK: (x0,x1,x2,x3,x4) => x0.dart_sqlite3_bind_blob(x1,x2,x3,x4),
      nL: () => globalThis.Int32Array,
      nM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      nN: (x0,x1) => x0.delete(x1),
      nO: x0 => x0.body,
      o: (x0,x1,x2,x3) => x0.addEventListener(x1,x2,x3),
      oB: Function.prototype.call.bind(DataView.prototype.setUint16),
      oC: (x0,x1) => { x0.id = x1 },
      oD: x0 => x0.visibilityState,
      oE: x0 => x0.scrollLeft,
      oF: x0 => x0.now(),
      oG: (x0,x1) => x0.removeProperty(x1),
      oH: (handle) => clearInterval(handle),
      oI: x0 => x0.headers,
      oJ: x0 => globalThis.Array.isArray(x0),
      oK: (x0,x1) => x0.dart_sqlite3_malloc(x1),
      oL: x0 => x0.byteLength,
      oM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      oN: (x0,x1) => x0.put(x1),
      oO: (x0,x1) => new OffscreenCanvas(x0,x1),
      p: b => !!b,
      pB: Function.prototype.call.bind(DataView.prototype.setUint8),
      pC: (x0,x1) => { x0.nonce = x1 },
      pD: (x0,x1,x2) => x0.removeEventListener(x1,x2),
      pE: x0 => x0.offsetLeft,
      pF: x0 => x0.performance,
      pG: (x0,x1) => x0.add(x1),
      pH: (ms, c) =>
      setInterval(() => dartInstance.exports.$invokeCallback(c), ms),
      pI: x0 => x0.signal,
      pJ: x0 => x0.table,
      pK: (x0,x1,x2,x3,x4) => x0.dart_sqlite3_bind_text(x1,x2,x3,x4),
      pL: x0 => x0.synchronizationBuffer,
      pM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      pN: (x0,x1,x2) => x0.postMessage(x1,x2),
      pO: x0 => x0.assetBase,
      q: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      qB: Function.prototype.call.bind(DataView.prototype.setInt8),
      qC: x0 => x0.nonce,
      qD: x0 => x0.disconnect(),
      qE: x0 => x0.offsetParent,
      qF: x0 => new Uint8Array(x0),
      qG: x0 => x0.data,
      qH: () => Date.now(),
      qI: () => {
        return typeof process != "undefined" &&
               Object.prototype.toString.call(process) == "[object process]" &&
               process.platform == "win32"
      },
      qJ: x0 => x0.kind,
      qK: (x0,x1,x2,x3) => x0.sqlite3_bind_double(x1,x2,x3),
      qL: (x0,x1,x2) => x0.postMessage(x1,x2),
      qM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      qN: x0 => x0.randomUUID(),
      qO: x0 => x0.loader,
      r: (x0,x1) => x0.focus(x1),
      rB: Function.prototype.call.bind(DataView.prototype.getInt8),
      rC: () => globalThis.window.flutterConfiguration,
      rD: x0 => new Intl.Locale(x0),
      rE: (o, p, r) => o.replace(p, () => r),
      rF: (x0,x1,x2) => x0.slice(x1,x2),
      rG: (x0,x1) => { x0.scrollTop = x1 },
      rH: Function.prototype.call.bind(DataView.prototype.getBigInt64),
      rI: () => {
        // On browsers return `globalThis.location.href`
        if (globalThis.location != null) {
          return globalThis.location.href;
        }
        return null;
      },
      rJ: (x0,x1) => x0.postMessage(x1),
      rK: (x0,x1,x2,x3) => x0.sqlite3_bind_int64(x1,x2,x3),
      rL: x0 => new SharedArrayBuffer(x0),
      rM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      rN: () => globalThis.crypto,
      rO: () => globalThis._flutter,
      s: () => ({}),
      sB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Int8Array) return 1;
        return 2;
      },
      sC: (x0,x1) => x0.attachShadow(x1),
      sD: x0 => x0.region,
      sE: (o, p, r) => o.replaceAll(p, () => r),
      sF: (x0,x1) => x0.decode(x1),
      sG: (x0,x1,x2) => x0.setSelectionRange(x1,x2),
      sH: Function.prototype.call.bind(DataView.prototype.setBigInt64),
      sI: (x0,x1) => x0.revokeObjectURL(x1),
      sJ: (x0,x1) => ({kind: x0,table: x1}),
      sK: x0 => globalThis.BigInt(x0),
      sL: (x0,x1,x2,x3) => ({clientVersion: x0,root: x1,synchronizationBuffer: x2,communicationBuffer: x3}),
      sM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3,x4) { return wasmFunction(f,arguments.length,x0,x1,x2,x3,x4) }),
      sN: x0 => x0.port2,
      t: (o, p, v) => o[p] = v,
      tB: (o, start, length) => new Float64Array(o.buffer, o.byteOffset + start, length),
      tC: (x0,x1) => x0.createElement(x1),
      tD: x0 => x0.script,
      tE: x0 => x0.deltaMode,
      tF: (x0,x1) => x0.adoptText(x1),
      tG: (x0,x1) => { x0.value = x1 },
      tH: (o, start, length) => new BigInt64Array(o.buffer, o.byteOffset + start, length),
      tI: (x0,x1) => { x0.src = x1 },
      tJ: () => ({}),
      tK: (x0,x1,x2) => x0.sqlite3_bind_null(x1,x2),
      tL: x0 => x0.close(),
      tM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      tN: x0 => x0.terminate(),
      u: () => [],
      uB: (o, start, length) => new Float32Array(o.buffer, o.byteOffset + start, length),
      uC: x0 => x0.scale,
      uD: x0 => x0.language,
      uE: x0 => x0.deltaY,
      uF: x0 => x0.first(),
      uG: (x0,x1,x2) => x0.setSelectionRange(x1,x2),
      uH: o => o.byteLength,
      uI: (x0,x1,x2,x3,x4) => globalThis.createImageBitmap(x0,x1,x2,x3,x4),
      uJ: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      uK: (x0,x1) => x0.sqlite3_bind_parameter_count(x1),
      uL: x0 => x0.getSize(),
      uM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      uN: (x0,x1) => new SharedWorker(x0,x1),
      v: (a, i) => a.push(i),
      vB: (o, start, length) => new Uint32Array(o.buffer, o.byteOffset + start, length),
      vC: x0 => x0.visualViewport,
      vD: x0 => x0.languages,
      vE: x0 => x0.deltaX,
      vF: x0 => x0.next(),
      vG: (x0,x1) => { x0.value = x1 },
      vH: (x0,x1,x2) => x0.insertBefore(x1,x2),
      vI: x0 => x0.naturalHeight,
      vJ: (x0,x1,x2,x3) => x0.request(x1,x2,x3),
      vK: (x0,x1) => x0.sqlite3_stmt_isexplain(x1),
      vL: (x0,x1) => x0.truncate(x1),
      vM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      vN: x0 => x0.start(),
      w: x0 => new Int8Array(x0),
      wB: (o, start, length) => new Int32Array(o.buffer, o.byteOffset + start, length),
      wC: x0 => x0.devicePixelRatio,
      wD: (x0,x1) => x0.observe(x1),
      wE: x0 => x0.wheelDeltaY,
      wF: x0 => x0.current(),
      wG: s => {
        if (/[[\]{}()*+?.\\^$|]/.test(s)) {
            s = s.replace(/[[\]{}()*+?.\\^$|]/g, '\\$&');
        }
        return s;
      },
      wH: x0 => x0.id,
      wI: x0 => x0.naturalWidth,
      wJ: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      wK: (x0,x1) => x0.dart_sqlite3_free(x1),
      wL: x0 => ({at: x0}),
      wM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      wN: x0 => x0.port,
      x: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI8ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      xB: (o, start, length) => new Uint16Array(o.buffer, o.byteOffset + start, length),
      xC: x0 => x0.height,
      xD: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      xE: x0 => x0.wheelDeltaX,
      xF: (x0,x1) => new Intl.v8BreakIterator(x0,x1),
      xG: x0 => x0.value,
      xH: x0 => x0.offsetHeight,
      xI: x0 => x0.decode(),
      xJ: (o, p, v) => o[p] = v,
      xK: (x0,x1,x2,x3,x4,x5,x6) => x0.sqlite3_prepare_v3(x1,x2,x3,x4,x5,x6),
      xL: (x0,x1) => x0.write(x1),
      xM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      xN: (x0,x1) => x0.getItem(x1),
      y: x0 => new Uint8Array(x0),
      yB: (o, start, length) => new Int16Array(o.buffer, o.byteOffset + start, length),
      yC: x0 => x0.width,
      yD: x0 => new ResizeObserver(x0),
      yE: x0 => x0.key,
      yF: x0 => x0.v8BreakIterator,
      yG: x0 => x0.selectionDirection,
      yH: x0 => x0.offsetWidth,
      yI: (x0,x1) => { x0.decoding = x1 },
      yJ: (o,s,v) => o[s] = v,
      yK: (x0,x1,x2,x3,x4,x5) => x0.sqlite3_exec(x1,x2,x3,x4,x5),
      yL: (x0,x1,x2) => x0.write(x1,x2),
      yM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3,x4) { return wasmFunction(f,arguments.length,x0,x1,x2,x3,x4) }),
      yN: x0 => x0.localStorage,
      z: x0 => new Uint8ClampedArray(x0),
      zB: (o, start, length) => new Uint8ClampedArray(o.buffer, o.byteOffset + start, length),
      zC: x0 => x0.screen,
      zD: (x0,x1) => x0.getPropertyValue(x1),
      zE: x0 => x0.identifier,
      zF: () => globalThis.Intl,
      zG: x0 => x0.selectionStart,
      zH: x0 => x0.stopPropagation(),
      zI: (x0,x1) => { x0.crossOrigin = x1 },
      zJ: () => Symbol("jsBoxedDartObjectProperty"),
      zK: (x0,x1) => x0.sqlite3_changes(x1),
      zL: x0 => x0.createSyncAccessHandle(),
      zM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      zN: () => globalThis.window,

    };

    const baseImports = {
      _: dart2wasm,
      Math: Math,
      Date: Date,
      Object: Object,
      Array: Array,
      Reflect: Reflect,
      WebAssembly: {
        JSTag: WebAssembly.JSTag,
      },
      "": new Proxy({}, { get(_, prop) { return prop; } }),

    };

    const jsStringPolyfill = {
      "charCodeAt": (s, i) => s.charCodeAt(i),
      "compare": (s1, s2) => {
        if (s1 < s2) return -1;
        if (s1 > s2) return 1;
        return 0;
      },
      "concat": (s1, s2) => s1 + s2,
      "equals": (s1, s2) => s1 === s2,
      "fromCharCode": (i) => String.fromCharCode(i),
      "length": (s) => s.length,
      "substring": (s, a, b) => s.substring(a, b),
      "fromCharCodeArray": (a, start, end) => {
        if (end <= start) return '';

        const read = dartInstance.exports.$wasmI16ArrayGet;
        let result = '';
        let index = start;
        const chunkLength = Math.min(end - index, 500);
        let array = new Array(chunkLength);
        while (index < end) {
          const newChunkLength = Math.min(end - index, 500);
          for (let i = 0; i < newChunkLength; i++) {
            array[i] = read(a, index++);
          }
          if (newChunkLength < chunkLength) {
            array = array.slice(0, newChunkLength);
          }
          result += String.fromCharCode(...array);
        }
        return result;
      },
      "intoCharCodeArray": (s, a, start) => {
        if (s === '') return 0;

        const write = dartInstance.exports.$wasmI16ArraySet;
        for (var i = 0; i < s.length; ++i) {
          write(a, start++, s.charCodeAt(i));
        }
        return s.length;
      },
      "test": (s) => typeof s == "string",
    };


    

    dartInstance = await WebAssembly.instantiate(this.module, {
      ...baseImports,
      ...additionalImports,
      
      "wasm:js-string": jsStringPolyfill,
    });

    return new InstantiatedApp(this, dartInstance);
  }
}

class InstantiatedApp {
  constructor(compiledApp, instantiatedModule) {
    this.compiledApp = compiledApp;
    this.instantiatedModule = instantiatedModule;
  }

  // Call the main function with the given arguments.
  invokeMain(...args) {
    this.instantiatedModule.exports.$invokeMain(args);
  }
}
