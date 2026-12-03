import { createReadStream } from "node:fs";
import { open, stat } from "node:fs/promises";
import { createInterface } from "node:readline";
import { extname } from "node:path";

export async function inspectModel(file, signal) {
  const size = (await stat(file)).size;
  const format = extname(file).toLowerCase();
  if (format === ".obj") {
    let vertices = 0, faces = 0, trianglesAfterTriangulation = 0;
    const stream = createReadStream(file, { encoding: "utf8", signal });
    const lines = createInterface({ input: stream, crlfDelay: Infinity });
    try {
      for await (const line of lines) {
        const value = line.split("#", 1)[0].trim();
        if (/^v\s/.test(value)) vertices++;
        if (/^f\s/.test(value)) {
          faces++;
          trianglesAfterTriangulation += Math.max(0, value.split(/\s+/).length - 3);
        }
      }
      signal?.throwIfAborted();
    } finally { lines.close(); stream.destroy(); }
    return { format, bytes: size, vertices, faces, trianglesAfterTriangulation };
  }
  if (format !== ".glb") return { format, bytes: size, geometry: "Use the native application's scene statistics" };
  const handle = await open(file, "r");
  try {
    const header = Buffer.alloc(20);
    const read = await handle.read(header, 0, 20, 0);
    if (read.bytesRead !== 20 || header.toString("ascii", 0, 4) !== "glTF" ||
        header.readUInt32LE(4) !== 2 || header.readUInt32LE(8) !== size ||
        header.toString("ascii", 16, 20) !== "JSON") throw Error("Invalid GLB 2 header");
    const length = header.readUInt32LE(12);
    if (length > size - 20 || length > 32*1024*1024) throw Error("Invalid or oversized GLB JSON chunk");
    const chunks = [];
    for await (const chunk of handle.createReadStream({start:20,end:19+length,autoClose:false,signal})) chunks.push(chunk);
    const doc = JSON.parse(Buffer.concat(chunks).toString("utf8"));
    return { format, bytes: size, meshes: doc.meshes?.length ?? 0, nodes: doc.nodes?.length ?? 0,
      materials: doc.materials?.length ?? 0, animations: doc.animations?.length ?? 0,
      primitives: (doc.meshes ?? []).reduce((n,m) => n + m.primitives.length, 0) };
  } finally { await handle.close(); }
}
