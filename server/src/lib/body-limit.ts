export class BodyTooLargeError extends Error {
	constructor(maxBytes: number) {
		super(`Request body exceeds ${maxBytes} byte limit`);
		this.name = "BodyTooLargeError";
	}
}

export async function readBodyWithLimit(request: Request, maxBytes: number): Promise<Uint8Array> {
	const contentLengthHeader = request.headers.get("Content-Length");
	if (contentLengthHeader) {
		const declared = Number(contentLengthHeader);
		if (Number.isFinite(declared) && declared > maxBytes) {
			throw new BodyTooLargeError(maxBytes);
		}
	}

	const body = request.body;
	if (!body) {
		return new Uint8Array(0);
	}

	const reader = body.getReader();
	const chunks: Uint8Array[] = [];
	let total = 0;

	try {
		while (true) {
			const { done, value } = await reader.read();
			if (done) break;
			if (!value || value.byteLength === 0) continue;
			total += value.byteLength;
			if (total > maxBytes) {
				await reader.cancel().catch(() => {});
				throw new BodyTooLargeError(maxBytes);
			}
			chunks.push(value);
		}
	} finally {
		reader.releaseLock();
	}

	if (chunks.length === 1) {
		return chunks[0];
	}

	const merged = new Uint8Array(total);
	let offset = 0;
	for (const chunk of chunks) {
		merged.set(chunk, offset);
		offset += chunk.byteLength;
	}
	return merged;
}
