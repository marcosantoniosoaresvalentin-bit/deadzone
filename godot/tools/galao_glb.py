#!/usr/bin/env python3
"""Ferramenta (roda no computador, não vai no jogo): abre o GLB do galão de combustível enviado pelo dono do jogo.

O arquivo vem comprimido com EXT_meshopt_compression (+ KHR_mesh_quantization), que o Godot não lê. Aqui os
buffers são decodificados (codec de vértices v0, codec de índices v1 e o filtro exponencial, como na
especificação da extensão) e gravados crus para tools/build_galao.gd:
  p.bin (posições float32 xyz), n.bin (normais float32), uv.bin (float32), i.bin (índices int32)
e as texturas do modelo reduzidas para o celular: cor.jpg e normal.jpg (1024) e orm.jpg (512: oclusão, rugosidade
e metal nos canais R, G e B).
uso: python3 -I tools/galao_glb.py <galao.glb> <pasta de saída>
"""
import io
import json
import os
import struct
import sys

import numpy as np
from PIL import Image

TEX = 1024


def unzigzag8(v):
    return ((-(v & 1)) ^ (v >> 1)) & 0xFF


def _group(data, pos, bitslog2, out, at):
    if bitslog2 == 0:
        out[at:at + 16] = bytes(16)
        return pos
    if bitslog2 == 3:
        out[at:at + 16] = data[pos:pos + 16]
        return pos + 16
    bits = 1 << bitslog2                  # 2 ou 4 bits por valor
    nb = 2 * bits                         # 16 valores
    var = pos + nb
    mask = (1 << bits) - 1
    k = 0
    for b in range(nb):
        byte = data[pos + b]
        for _ in range(8 // bits):
            enc = (byte >> (8 - bits)) & mask
            byte = (byte << bits) & 0xFF
            if enc == mask:
                out[at + k] = data[var]
                var += 1
            else:
                out[at + k] = enc
            k += 1
    return var


def _bytes(data, pos, size):
    groups = size // 16
    hs = (groups + 3) // 4
    head = data[pos:pos + hs]
    pos += hs
    out = bytearray(size)
    for g in range(groups):
        pos = _group(data, pos, (head[g // 4] >> ((g % 4) * 2)) & 3, out, g * 16)
    return pos, out


def vertex_buffer(data, count, stride):
    if data[0] & 0xF0 != 0xA0 or data[0] & 0x0F != 0:
        raise ValueError("codec de vértices desconhecido %02x" % data[0])
    pos = 1
    tail = max(stride, 32)
    last = bytearray(data[len(data) - stride:])           # o 1º vértice fica no fim do bloco final
    block = min((8192 // stride) & ~15, 256)
    out = bytearray(count * stride)
    vo = 0
    while vo < count:
        bs = min(block, count - vo)
        aligned = (bs + 15) & ~15
        for k in range(stride):
            pos, buf = _bytes(data, pos, aligned)
            p = last[k]
            o = vo * stride + k
            for i in range(bs):
                p = (unzigzag8(buf[i]) + p) & 0xFF
                out[o] = p
                o += stride
            last[k] = p
        vo += bs
    if len(data) - pos != tail:
        raise ValueError("sobrou %d bytes (esperado %d)" % (len(data) - pos, tail))
    return bytes(out)


def _vbyte(data, pos):
    lead = data[pos]
    pos += 1
    if lead < 128:
        return lead, pos
    r = lead & 127
    sh = 7
    for _ in range(4):
        g = data[pos]
        pos += 1
        r |= (g & 127) << sh
        sh += 7
        if g < 128:
            break
    return r, pos


def _index(data, pos, last):
    v, pos = _vbyte(data, pos)
    d = (v >> 1) ^ -(v & 1)
    return (last + d) & 0xFFFFFFFF, pos


def index_buffer(data, count):
    if data[0] & 0xF0 != 0xE0:
        raise ValueError("codec de índices desconhecido %02x" % data[0])
    version = data[0] & 0x0F
    ef = [[0, 0] for _ in range(16)]
    vf = [0] * 16
    eo = 0
    vo = 0
    nxt = 0
    last = 0
    fecmax = 13 if version >= 1 else 15
    cp = 1
    pos = 1 + count // 3
    aux = data[len(data) - 16:]
    out = []
    for _ in range(0, count, 3):
        ct = data[cp]
        cp += 1
        if ct < 0xF0:
            fe = ct >> 4
            a, b = ef[(eo - 1 - fe) & 15]
            fec = ct & 15
            if fec < fecmax:
                c = nxt if fec == 0 else vf[(vo - 1 - fec) & 15]
                f0 = 1 if fec == 0 else 0
                nxt += f0
                vf[vo] = c
                vo = (vo + f0) & 15
            else:
                if fec != 15:
                    c = (last + (fec - (fec ^ 3))) & 0xFFFFFFFF
                else:
                    c, pos = _index(data, pos, last)
                last = c
                vf[vo] = c
                vo = (vo + 1) & 15
            ef[eo] = [c, b]
            eo = (eo + 1) & 15
            ef[eo] = [a, c]
            eo = (eo + 1) & 15
            out += (a, b, c)
        elif ct < 0xFE:
            ca = aux[ct & 15]
            feb = ca >> 4
            fec = ca & 15
            a = nxt
            nxt += 1
            b = nxt if feb == 0 else vf[(vo - feb) & 15]
            fb0 = 1 if feb == 0 else 0
            nxt += fb0
            c = nxt if fec == 0 else vf[(vo - fec) & 15]
            fc0 = 1 if fec == 0 else 0
            nxt += fc0
            out += (a, b, c)
            vf[vo] = a
            vo = (vo + 1) & 15
            vf[vo] = b
            vo = (vo + fb0) & 15
            vf[vo] = c
            vo = (vo + fc0) & 15
            for e in ((b, a), (c, b), (a, c)):
                ef[eo] = list(e)
                eo = (eo + 1) & 15
        else:
            ca = data[pos]
            pos += 1
            fea = 0 if ct == 0xFE else 15
            feb = ca >> 4
            fec = ca & 15
            if ca == 0:
                nxt = 0
            a = 0
            if fea == 0:
                a = nxt
                nxt += 1
            if feb == 0:
                b = nxt
                nxt += 1
            else:
                b = vf[(vo - feb) & 15]
            if fec == 0:
                c = nxt
                nxt += 1
            else:
                c = vf[(vo - fec) & 15]
            if fea == 15:
                a, pos = _index(data, pos, last)
                last = a
            if feb == 15:
                b, pos = _index(data, pos, last)
                last = b
            if fec == 15:
                c, pos = _index(data, pos, last)
                last = c
            out += (a, b, c)
            vf[vo] = a
            vo = (vo + 1) & 15
            vf[vo] = b
            vo = (vo + (1 if feb in (0, 15) else 0)) & 15
            vf[vo] = c
            vo = (vo + (1 if fec in (0, 15) else 0)) & 15
            for e in ((b, a), (c, b), (a, c)):
                ef[eo] = list(e)
                eo = (eo + 1) & 15
    return np.array(out, dtype=np.int64)


def exp_filter(raw):
    v = np.frombuffer(raw, dtype=np.uint32).astype(np.int64)
    m = ((v & 0xFFFFFF) ^ 0x800000) - 0x800000          # mantissa de 24 bits com sinal
    e = ((v >> 24) ^ 0x80) - 0x80                       # expoente de 8 bits com sinal
    return (m * np.power(2.0, e)).astype(np.float32)


def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    d = open(src, "rb").read()
    off = 12
    chunks = []
    while off < len(d):
        cl, ct = struct.unpack("<II", d[off:off + 8])
        chunks.append(d[off + 8:off + 8 + cl])
        off += 8 + cl
    js = json.loads(chunks[0])
    binc = chunks[1]
    views = js["bufferViews"]

    def view(i):
        bv = views[i]
        ext = bv.get("extensions", {}).get("EXT_meshopt_compression")
        if ext is None:
            o = bv.get("byteOffset", 0)
            return binc[o:o + bv["byteLength"]], None
        o = ext.get("byteOffset", 0)
        comp = binc[o:o + ext["byteLength"]]
        if ext["mode"] == "ATTRIBUTES":
            raw = vertex_buffer(comp, ext["count"], ext["byteStride"])
        elif ext["mode"] == "TRIANGLES":
            return index_buffer(comp, ext["count"]), ext
        else:
            raise ValueError("modo " + ext["mode"])
        return raw, ext

    prim = js["meshes"][0]["primitives"][0]
    acc = js["accessors"]
    a_p = acc[prim["attributes"]["POSITION"]]
    a_n = acc[prim["attributes"]["NORMAL"]]
    a_uv = acc[prim["attributes"]["TEXCOORD_0"]]
    a_i = acc[prim["indices"]]
    raw, ext = view(a_p["bufferView"])
    P = exp_filter(raw).reshape(-1, 3) if ext and ext.get("filter") == "EXPONENTIAL" else np.frombuffer(raw, np.float32).reshape(-1, 3)
    raw, ext = view(a_n["bufferView"])
    N = np.frombuffer(raw, np.int8).reshape(-1, 4)[:, :3].astype(np.float32) / 127.0
    N = np.maximum(N, -1.0)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
    raw, ext = view(a_uv["bufferView"])
    UV = exp_filter(raw).reshape(-1, 2) if ext and ext.get("filter") == "EXPONENTIAL" else np.frombuffer(raw, np.float32).reshape(-1, 2)
    I, _ = view(a_i["bufferView"])
    n = a_p["count"]
    print("vértices", n, "triângulos", len(I) // 3, "índice máx", int(I.max()))
    print("caixa", P.min(axis=0), P.max(axis=0), "(no arquivo:", a_p["min"], a_p["max"], ")")
    print("uv", UV.min(axis=0), UV.max(axis=0))
    if int(I.max()) >= n:
        raise ValueError("índice fora da lista de vértices")
    P.astype(np.float32).tofile(os.path.join(out, "p.bin"))
    N.astype(np.float32).tofile(os.path.join(out, "n.bin"))
    UV.astype(np.float32).tofile(os.path.join(out, "uv.bin"))
    I.astype(np.int32).tofile(os.path.join(out, "i.bin"))
    mat = js["materials"][0]
    pbr = mat.get("pbrMetallicRoughness", {})
    tex = js["textures"]
    imgs = js["images"]
    for nm, ti, q, sz in (("cor", pbr.get("baseColorTexture", {}).get("index"), 88, TEX),
                          ("orm", pbr.get("metallicRoughnessTexture", {}).get("index"), 90, TEX // 2),
                          ("normal", mat.get("normalTexture", {}).get("index"), 94, TEX)):
        if ti is None:
            continue
        im = imgs[tex[ti]["source"]]
        data, _ = view(im["bufferView"])
        img = Image.open(io.BytesIO(data))
        print(nm, img.size, img.mode)
        img = img.convert("RGB").resize((sz, sz), Image.LANCZOS)
        img.save(os.path.join(out, nm + ".jpg"), quality=q, optimize=True)


if __name__ == "__main__":
    main()
