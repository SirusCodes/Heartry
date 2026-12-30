export const MAX_INLINE_BASE64_LEN = 1024;
export const MAX_TEMPLATE_JSON_DEPTH = 32;
export const ASSET_ID_RE = /^[a-f0-9]{64}$/;

export class TemplateJsonDepthError extends Error {
	constructor(maxDepth = MAX_TEMPLATE_JSON_DEPTH) {
		super(`Template JSON exceeds maximum nesting depth of ${maxDepth}`);
		this.name = "TemplateJsonDepthError";
	}
}

export function hasLargeInlineBase64(root: unknown, maxDepth = MAX_TEMPLATE_JSON_DEPTH): boolean {
	const stack: Array<{ node: unknown; depth: number }> = [{ node: root, depth: 0 }];
	while (stack.length > 0) {
		const current = stack.pop()!;
		const { node, depth } = current;
		if (!node || typeof node !== "object") continue;
		if (depth > maxDepth) {
			throw new TemplateJsonDepthError(maxDepth);
		}
		if (Array.isArray(node)) {
			for (let i = 0; i < node.length; i++) {
				const item = node[i];
				if (item && typeof item === "object") {
					stack.push({ node: item, depth: depth + 1 });
				}
			}
			continue;
		}
		const record = node as Record<string, unknown>;
		if (typeof record.image_base64 === "string" && record.image_base64.length > MAX_INLINE_BASE64_LEN) {
			return true;
		}
		const values = Object.values(record);
		for (let i = 0; i < values.length; i++) {
			const value = values[i];
			if (value && typeof value === "object") {
				stack.push({ node: value, depth: depth + 1 });
			}
		}
	}
	return false;
}

export function extractAssetIdsFromTemplateTree(root: unknown, out: Set<string>, maxDepth = MAX_TEMPLATE_JSON_DEPTH): void {
	const stack: Array<{ node: unknown; depth: number }> = [{ node: root, depth: 0 }];
	while (stack.length > 0) {
		const current = stack.pop()!;
		const { node, depth } = current;
		if (!node || typeof node !== "object") continue;
		if (depth > maxDepth) {
			throw new TemplateJsonDepthError(maxDepth);
		}
		if (Array.isArray(node)) {
			for (let i = 0; i < node.length; i++) {
				const item = node[i];
				if (item && typeof item === "object") {
					stack.push({ node: item, depth: depth + 1 });
				}
			}
			continue;
		}
		const record = node as Record<string, unknown>;
		if (typeof record.image_asset_id === "string" && ASSET_ID_RE.test(record.image_asset_id)) {
			out.add(record.image_asset_id);
		}
		const values = Object.values(record);
		for (let i = 0; i < values.length; i++) {
			const value = values[i];
			if (value && typeof value === "object") {
				stack.push({ node: value, depth: depth + 1 });
			}
		}
	}
}
