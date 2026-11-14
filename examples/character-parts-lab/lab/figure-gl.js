// Character parts lab: draws the rig's posed parts (rig.meshes after rig.pose) with WebGL, one textured triangle mesh per part.
// Shared by the lab page, the walk review page and the action editor (build.py inlines it). No libraries.
//
//   const fig = createFigureGL(canvas, ART, rig.meshes);
//   fig.draw(scale, ox, oy);   // device px per art unit; screen position of the rig's origin (y down on screen)
//   fig.draw(scale, ox, oy, 0, null, { swaps, order, bones, alpha, clear });   // the action player's frame (clips/FORMAT.md)
//
// Part swaps: swaps maps a part to an attachment name ("none" hides it). Attachments live in ART.attachments["part:name"] as
// { src, bbox? }: drawn with the part's mesh when the box is the part's own, else as one quad on the part's rigid bone (pass bones,
// what rig.pose returns). A missing attachment draws the part's own art and is listed by fig.missing().
// Rig v2 (a rig made with parts: 'v2'): each slot's mesh carries its attachments' meshes (mesh.attachments), each with its own
// image (ART.images[mesh.image], real art or a stand-in); swaps maps a slot to one of them, and a name the slot lacks draws its
// default and is listed by fig.missing() as "slot:name".
// order: part names back to front (rig.orderFor, or orderFor here, from an arrangement of CLIP_ORDERS_V2 or a { move, after }
// object); alpha: opacity for onion skins; clear: false draws over what is there.
'use strict';
function createFigureGL(canvas, ART, meshes, opts) {
  const gl = canvas.getContext('webgl', { premultipliedAlpha: true, antialias: true, alpha: true, preserveDrawingBuffer: !!(opts && opts.preserve) });
  const vs = `attribute vec2 p; attribute vec2 uv; uniform vec3 m0; uniform vec3 m1; varying vec2 v;
void main(){ v = uv; gl_Position = vec4(dot(m0, vec3(p,1.0)), dot(m1, vec3(p,1.0)), 0.0, 1.0); }`;
  // mode 0: the painting; 1: grey; 2: one ink (silhouette). alpha scales the result (premultiplied)
  const fs = `precision mediump float; varying vec2 v; uniform sampler2D t; uniform int mode; uniform vec3 ink; uniform float alpha;
void main(){ vec4 c = texture2D(t, v);
  if (mode == 1) { float g = dot(c.rgb, vec3(0.299, 0.587, 0.114)); c.rgb = vec3(g); }
  else if (mode == 2) { c.rgb = ink * c.a; }
  gl_FragColor = c * alpha; }`;
  const sh = (type, src) => { const s = gl.createShader(type); gl.shaderSource(s, src); gl.compileShader(s); if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s)); return s; };
  const prog = gl.createProgram(); gl.attachShader(prog, sh(gl.VERTEX_SHADER, vs)); gl.attachShader(prog, sh(gl.FRAGMENT_SHADER, fs)); gl.linkProgram(prog); gl.useProgram(prog);
  const loc = { p: gl.getAttribLocation(prog, 'p'), uv: gl.getAttribLocation(prog, 'uv'), m0: gl.getUniformLocation(prog, 'm0'), m1: gl.getUniformLocation(prog, 'm1'),
    mode: gl.getUniformLocation(prog, 'mode'), ink: gl.getUniformLocation(prog, 'ink'), alpha: gl.getUniformLocation(prog, 'alpha') };
  gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
  gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true);
  const texture = src => {
    const t = { tex: gl.createTexture(), ready: false };
    const img = new Image();
    img.onload = () => {
      gl.bindTexture(gl.TEXTURE_2D, t.tex);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, img);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
      t.ready = true;
    };
    img.src = src;
    return t;
  };
  // A mesh's image: rig v2 meshes (geo.slot) name theirs (ART.images), version 1 meshes are the parts (a rig v2 joint fill of the same
  // name, tools/art_fill.py, is not theirs)
  const srcOf = geo => ((!geo.slot && ART.parts && ART.parts[geo.name]) || (geo.image && ART.images && ART.images[geo.image]) || ART.parts[geo.image || geo.name]).src;
  const glMesh = geo => {
    const m = { geo, tx: texture(srcOf(geo)), pbuf: gl.createBuffer(), ubuf: gl.createBuffer(), ibuf: gl.createBuffer(), count: geo.idx.length };
    gl.bindBuffer(gl.ARRAY_BUFFER, m.ubuf); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(geo.uvs), gl.STATIC_DRAW);
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, m.ibuf); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, new Uint16Array(geo.idx), gl.STATIC_DRAW);
    gl.bindBuffer(gl.ARRAY_BUFFER, m.pbuf); gl.bufferData(gl.ARRAY_BUFFER, geo.pos.byteLength, gl.DYNAMIC_DRAW);
    return m;
  };
  const parts = meshes.map(geo => {
    const m = glMesh(geo);
    if (geo.attachments) m.att = Object.fromEntries(Object.entries(geo.attachments).map(([a, g]) => [a, g === geo ? m : glMesh(g)]));
    return m;
  });
  const allParts = parts.flatMap(m => [m, ...Object.values(m.att || {}).filter(x => x !== m)]);
  const byName = Object.fromEntries(parts.map((m, i) => [m.geo.name, i]));
  // Attachments, made on first use; one quad (two triangles) for an attachment with its own box
  const att = {}, missing = new Set();
  const quad = { ubuf: gl.createBuffer(), ibuf: gl.createBuffer(), pbuf: gl.createBuffer(), pos: new Float32Array(8) };
  gl.bindBuffer(gl.ARRAY_BUFFER, quad.ubuf); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([0, 0, 1, 0, 0, 1, 1, 1]), gl.STATIC_DRAW);
  gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, quad.ibuf); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, new Uint16Array([0, 1, 2, 1, 3, 2]), gl.STATIC_DRAW);
  gl.bindBuffer(gl.ARRAY_BUFFER, quad.pbuf); gl.bufferData(gl.ARRAY_BUFFER, 32, gl.DYNAMIC_DRAW);
  function attachment(part, name) {
    const key = `${part}:${name}`;
    if (att[key] !== undefined) return att[key];
    const a = ART.attachments && ART.attachments[key];
    if (!a) { missing.add(key); return null; }
    const own = !a.bbox || a.bbox.join() === ART.parts[part].bbox.join();
    att[key] = { tx: texture(a.src), own, bbox: a.bbox || ART.parts[part].bbox };
    return att[key];
  }
  const bind = (buf, loc2, n) => { gl.bindBuffer(gl.ARRAY_BUFFER, buf); gl.enableVertexAttribArray(loc2); gl.vertexAttribPointer(loc2, n, gl.FLOAT, false, 0, 0); };
  return {
    gl,
    ready: () => allParts.every(m => m.tx.ready),
    missing: () => [...missing],
    // Back-to-front part names for a draw-order arrangement ({ move, after }), or the rig's own order
    // arr: an arrangement object ({ move, after | before }) or a list of them, or (version 2) an arrangement's name
    orderFor(arr) {
      const names = parts.map(m => m.geo.name);
      if (typeof arr === 'string') arr = (typeof CLIP_ORDERS_V2 !== 'undefined' ? CLIP_ORDERS_V2 : {})[arr];
      if (!arr) return names;
      if (typeof orderParts === 'function') return orderParts(names, arr);
      const rest = names.filter(n => !arr.move.includes(n)), at = rest.indexOf(arr.after) + 1;
      return [...rest.slice(0, at), ...arr.move.filter(n => n in byName), ...rest.slice(at)];
    },
    draw(scale, ox, oy, mode, ink, o) {
      o = o || {};
      const cw = canvas.width, ch = canvas.height;
      gl.viewport(0, 0, cw, ch);
      if (o.clear !== false) { gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); }
      gl.uniform3f(loc.m0, 2 * scale / cw, 0, 2 * ox / cw - 1); gl.uniform3f(loc.m1, 0, 2 * scale / ch, 1 - 2 * oy / ch);
      gl.uniform1i(loc.mode, mode || 0); gl.uniform1f(loc.alpha, o.alpha === undefined ? 1 : o.alpha);
      const k = ink || [0.93, 0.93, 0.9]; gl.uniform3f(loc.ink, k[0], k[1], k[2]);
      const order = o.order ? o.order.map(n => byName[n]) : parts.map((m, i) => i);
      for (const i of order) {
        if (i === undefined) continue;
        const m = parts[i], sw = o.swaps && o.swaps[m.geo.name];
        if (sw === 'none') continue;
        if (m.att) {
          // Rig v2: the slot's current attachment, its own mesh and image
          let g = sw ? m.att[sw] : m;
          if (!g) { missing.add(`${m.geo.name}:${sw}`); g = m; }
          if (!g.tx.ready) g = m;
          if (!g.tx.ready) continue;
          gl.bindTexture(gl.TEXTURE_2D, g.tx.tex);
          gl.bindBuffer(gl.ARRAY_BUFFER, g.pbuf); gl.bufferSubData(gl.ARRAY_BUFFER, 0, g.geo.pos); bind(g.pbuf, loc.p, 2);
          bind(g.ubuf, loc.uv, 2);
          gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, g.ibuf); gl.drawElements(gl.TRIANGLES, g.count, gl.UNSIGNED_SHORT, 0);
          continue;
        }
        const a = sw ? attachment(m.geo.name, sw) : null;
        const tex = a && a.tx.ready ? a.tx : m.tx;
        if (!tex.ready) continue;
        gl.bindTexture(gl.TEXTURE_2D, tex.tex);
        if (a && a.tx.ready && !a.own && o.bones) {
          // Its own box: the four corners through the part's rigid bone (art px -> rig units, y up)
          const B = o.bones[m.geo.rig.rigid], [x0, y0, x1, y1] = a.bbox;
          [[x0, y0], [x1, y0], [x0, y1], [x1, y1]].forEach(([x, y], j) => { const q = B(x / 240, -y / 240); quad.pos[2 * j] = q[0]; quad.pos[2 * j + 1] = q[1]; });
          gl.bindBuffer(gl.ARRAY_BUFFER, quad.pbuf); gl.bufferSubData(gl.ARRAY_BUFFER, 0, quad.pos); bind(quad.pbuf, loc.p, 2);
          bind(quad.ubuf, loc.uv, 2);
          gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, quad.ibuf); gl.drawElements(gl.TRIANGLES, 6, gl.UNSIGNED_SHORT, 0);
          continue;
        }
        gl.bindBuffer(gl.ARRAY_BUFFER, m.pbuf); gl.bufferSubData(gl.ARRAY_BUFFER, 0, m.geo.pos); bind(m.pbuf, loc.p, 2);
        bind(m.ubuf, loc.uv, 2);
        gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, m.ibuf); gl.drawElements(gl.TRIANGLES, m.count, gl.UNSIGNED_SHORT, 0);
      }
    },
  };
}
// Stand-ins until the illustrator paints the closed eyes (clips/FORMAT.md, "Part swaps"): made in the page from her own features
// layer, moving the upper lid's stroke down over the eye. eyesHalf: the lid halfway, the lower half of the eye white kept;
// eyesClosed: the lid's arc at the bottom of the eye (a closed, smiling eye). Resolves to ART.attachments entries.
function makeEyeStandIns(ART) {
  if (!ART.parts.features || !ART.parts.eye_hi) return Promise.resolve(ART.attachments || {});   // step 2 art: eye.* slots instead
  const load = src => new Promise(res => { const i = new Image(); i.onload = () => res(i); i.src = src; });
  return Promise.all([load(ART.parts.features.src), load(ART.parts.eye_hi.src)]).then(([f, e]) => {
    const fb = ART.parts.features.bbox, eb = ART.parts.eye_hi.bbox;
    // Rows and columns of the eye in the features layer (PSD px from its box): the lid's stroke is rows 31-44
    const EYE = { x0: 12, x1: 56, top: 30, bottom: 77, lid0: 31, lid1: 45 };
    const make = (drop, keepFrom) => {
      const c = document.createElement('canvas'); c.width = f.width; c.height = f.height;
      const g = c.getContext('2d');
      g.drawImage(f, 0, 0);
      g.clearRect(EYE.x0, EYE.top, EYE.x1 - EYE.x0, keepFrom - EYE.top);
      g.drawImage(f, EYE.x0, EYE.lid0, EYE.x1 - EYE.x0, EYE.lid1 - EYE.lid0, EYE.x0, EYE.lid0 + drop, EYE.x1 - EYE.x0, (EYE.lid1 - EYE.lid0) * 0.8);
      return c.toDataURL('image/png');
    };
    const half = (() => {
      const c = document.createElement('canvas'); c.width = e.width; c.height = e.height;
      const g = c.getContext('2d'); g.drawImage(e, 0, 0);
      g.clearRect(0, 0, e.width, (fb[1] + 30 + 13 + 6) - eb[1]);   // above the lowered lid
      return c.toDataURL('image/png');
    })();
    // The illustrator's own drawings (art/attachments/) win over the stand-ins
    ART.attachments = Object.assign({
      // the half eye keeps her eye from row 55, where the lowered lid ends (until 14 November 2026 from row 58: a band of eye
      // white across the pupil under the lid); make_standins.py's EYE_HALF and build_figure_parts.py's are the same numbers
      'features:eyesHalf': { src: make(13, 55), standIn: true },
      'features:eyesClosed': { src: make(27, EYE.bottom), standIn: true },
      'eye_hi:eyesHalf': { src: half, standIn: true },
    }, ART.attachments || {});
    return ART.attachments;
  });
}
