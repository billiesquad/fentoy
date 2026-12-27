// Bundle this worker using scripts/build-library-hash.cjs.
import { sha256 } from '@noble/hashes/sha2';
import { bytesToHex } from '@noble/hashes/utils';

self.onmessage = async ({ data: file }) => {
  const hasher = sha256.create();
  const chunkSize = 4 * 1024 * 1024;
  try {
    let last = -1;
    for (let offset = 0; offset < file.size; offset += chunkSize) {
      const data = await file.slice(offset, offset + chunkSize).arrayBuffer();
      if (data.byteLength !== Math.min(chunkSize, file.size - offset)) throw Error('Short read');
      hasher.update(new Uint8Array(data));
      const percent = Math.floor((offset + data.byteLength) * 100 / file.size);
      if (last !== percent) self.postMessage({ percent });
      last = percent;
    }
    self.postMessage({ digest: bytesToHex(hasher.digest()) });
  } catch {
    self.postMessage({ error: true });
  } finally {
    hasher.destroy();
  }
};
