const encoder = new TextEncoder();

export async function sha256Hex(input: string | ArrayBuffer | Uint8Array): Promise<string> {
	const data = typeof input === "string" ? encoder.encode(input) : input instanceof Uint8Array ? input : new Uint8Array(input);
	const digest = await crypto.subtle.digest("SHA-256", data);
	const bytes = new Uint8Array(digest);
	let hex = "";
	for (let i = 0; i < bytes.length; i++) {
		hex += bytes[i].toString(16).padStart(2, "0");
	}
	return hex;
}

export function generateOpaqueToken(byteLength = 32): string {
	const bytes = new Uint8Array(byteLength);
	crypto.getRandomValues(bytes);
	let binary = "";
	for (let i = 0; i < bytes.length; i++) {
		binary += String.fromCharCode(bytes[i]);
	}
	return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

export function canonicalPoemHashInput(poem: {
	title: string;
	poem: string;
	poemRichJson: string;
	createdAt: number | null;
	lastEdit: number | null;
	deletedAt: number | null;
	isHardDeleted: boolean;
}): string {
	return JSON.stringify({
		t: poem.title,
		p: poem.poem,
		r: poem.poemRichJson,
		c: poem.createdAt,
		l: poem.lastEdit,
		d: poem.deletedAt,
		h: poem.isHardDeleted,
	});
}

export function canonicalTemplateHashInput(template: {
	name: string;
	dataJson: string;
	isDefault: boolean;
	deletedAt: number | null;
}): string {
	return JSON.stringify({
		n: template.name,
		d: template.dataJson,
		def: template.isDefault,
		del: template.deletedAt,
	});
}

export function canonicalPrefsHashInput(prefs: {
	name: string | null;
	profileAssetId: string | null;
	theme: string;
	accentColor: number | null;
}): string {
	return JSON.stringify({
		n: prefs.name,
		p: prefs.profileAssetId,
		th: prefs.theme,
		a: prefs.accentColor,
	});
}
