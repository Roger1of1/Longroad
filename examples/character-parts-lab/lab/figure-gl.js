// Character parts lab: draws the rig's posed parts (rig.meshes after rig.pose) with WebGL, one textured triangle mesh per part.
// Shared by the lab page and the walk review page (build.py inlines it). No libraries.
//
//   const fig = createFigureGL(canvas, ART, rig.meshes);
//   fig.draw(scale, ox, oy);   // device px per art unit; screen position of the rig's origin (y down on screen)
'use strict';
function createFigureGL(canvas, ART, meshes, opts) {
  const gl = canvas.getContext('webgl', { premultipliedAlpha: true, antialias: true, alpha: true, preserveDrawingBuffer: !!(opts && opts.preserve) });
  const vs = `attribute vec2 p; attribute vec2 uv; uniform vec3 m0; uniform vec3 m1; varying vec2 v;
void main(){ v = uv; gl_Position = vec4(dot(m0, vec3(p,1.0)), dot(m1, vec3(p,1.0)), 0.0, 1.0); }`;
  // mode 0: the painting; 1: grey; 2: one ink (silhouette)
  const fs = `precision mediump float; varying vec2 v; uniform sampler2D t; uniform int mode; uniform vec3 ink;
void main(){ vec4 c = texture2D(t, v);
  if (mode == 1) { float g = dot(c.rgb, vec3(0.299, 0.587, 0.114)); c.rgb = vec3(g); }
  else if (mode == 2) { c.rgb = ink * c.a; }
  gl_FragColor = c; }`;
  const sh = (type, src) => { const s = gl.createShader(type); gl.shaderSource(s, src); gl.compileShader(s); if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s)); return s; };
  const prog = gl.createProgram(); gl.attachShader(prog, sh(gl.VERTEX_SHADER, vs)); gl.attachShader(prog, sh(gl.FRAGMENT_SHADER, fs)); gl.linkProgram(prog); gl.useProgram(prog);
  const loc = { p: gl.getAttribLocation(prog, 'p'), uv: gl.getAttribLocation(prog, 'uv'), m0: gl.getUniformLocation(prog, 'm0'), m1: gl.getUniformLocation(prog, 'm1'), mode: gl.getUniformLocation(prog, 'mode'), ink: gl.getUniformLocation(prog, 'ink') };
  gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
  gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true);
  const parts = meshes.map(geo => {
    const m = { geo, tex: gl.createTexture(), ready: false, pbuf: gl.createBuffer(), ubuf: gl.createBuffer(), ibuf: gl.createBuffer(), count: geo.idx.length };
    gl.bindBuffer(gl.ARRAY_BUFFER, m.ubuf); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(geo.uvs), gl.STATIC_DRAW);
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, m.ibuf); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, new Uint16Array(geo.idx), gl.STATIC_DRAW);
    gl.bindBuffer(gl.ARRAY_BUFFER, m.pbuf); gl.bufferData(gl.ARRAY_BUFFER, geo.pos.byteLength, gl.DYNAMIC_DRAW);
    const img = new Image();
    img.onload = () => {
      gl.bindTexture(gl.TEXTURE_2D, m.tex);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, img);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
      m.ready = true;
    };
    img.src = ART.parts[geo.name].src;
    return m;
  });
  return {
    gl,
    ready: () => parts.every(m => m.ready),
    draw(scale, ox, oy, mode, ink) {
      const cw = canvas.width, ch = canvas.height;
      gl.viewport(0, 0, cw, ch); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT);
      gl.uniform3f(loc.m0, 2 * scale / cw, 0, 2 * ox / cw - 1); gl.uniform3f(loc.m1, 0, 2 * scale / ch, 1 - 2 * oy / ch);
      gl.uniform1i(loc.mode, mode || 0);
      const k = ink || [0.93, 0.93, 0.9]; gl.uniform3f(loc.ink, k[0], k[1], k[2]);
      for (const m of parts) {
        if (!m.ready) continue;
        gl.bindTexture(gl.TEXTURE_2D, m.tex);
        gl.bindBuffer(gl.ARRAY_BUFFER, m.pbuf); gl.bufferSubData(gl.ARRAY_BUFFER, 0, m.geo.pos);
        gl.enableVertexAttribArray(loc.p); gl.vertexAttribPointer(loc.p, 2, gl.FLOAT, false, 0, 0);
        gl.bindBuffer(gl.ARRAY_BUFFER, m.ubuf); gl.enableVertexAttribArray(loc.uv); gl.vertexAttribPointer(loc.uv, 2, gl.FLOAT, false, 0, 0);
        gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, m.ibuf); gl.drawElements(gl.TRIANGLES, m.count, gl.UNSIGNED_SHORT, 0);
      }
    },
  };
}
