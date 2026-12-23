/**
 * 인스타 스토리에 올릴 내 트리 그림 (1080×1920 PNG) — 화면에 떠 있는 XmasTree 를 그대로 옮겨 그린다 (익명 이름은 빼고).
 * 스토리는 주소를 받지 않고 그림만 받는다. 링크는 올리는 사람이 링크 스티커로 붙이므로 트리 아래를 비워 둔다.
 */
const W = 1080;
const H = 1920;
const SCALE = 3; // 트리 그림(300×380) → 900×1140
const LEFT = (W - 300 * SCALE) / 2;
const TOP = 500;

export async function storyImage(tree: HTMLElement): Promise<File> {
	const night = tree.classList.contains('night');
	const orns = [...tree.querySelectorAll<HTMLElement>('.orn')].map((o) => {
		const size = 38;
		const x = (parseFloat(o.style.left) / 100) * 300 - size / 2;
		const y = (parseFloat(o.style.top) / 100) * 380 - size / 2;
		return `<svg x="${x}" y="${y}" width="${size}" height="${size}" viewBox="0 0 32 32" overflow="visible">${o.querySelector('svg')!.innerHTML}</svg>`;
	});
	const flakes = Array.from({ length: 40 }, (_, i) => ({ x: (i * 397 + 60) % W, y: (i * 613 + 40) % H, r: 4 + (i % 3) * 3 }))
		.filter(({ y }) => !(y > 210 && y < 510) && !(y > 1630 && y < 1720)) // 글자 자리는 비운다
		.map(({ x, y, r }) => `<circle cx="${x}" cy="${y}" r="${r}" fill="#fff" opacity="0.85"/>`);
	const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">
		<style>.halo *{stroke:#fff;stroke-width:7;stroke-dasharray:none;stroke-linejoin:round;opacity:1}.halo .cane{stroke-width:11.5}</style>
		<rect width="${W}" height="${H}" fill="${tree.style.backgroundColor}"/>${flakes.join('')}
		<g transform="translate(${LEFT} ${TOP}) scale(${SCALE})">${tree.querySelector('svg')!.innerHTML}${orns.join('')}</g></svg>`;

	const img = new Image();
	img.src = `data:image/svg+xml;charset=utf-8,${encodeURIComponent(svg)}`;
	await Promise.all([img.decode(), document.fonts.load("120px 'Lotteria Chab'", '내 트리에 편지를 달아줘').catch(() => {})]);

	const canvas = document.createElement('canvas');
	canvas.width = W;
	canvas.height = H;
	const c = canvas.getContext('2d')!;
	c.drawImage(img, 0, 0, W, H);
	c.textAlign = 'center';
	c.fillStyle = night ? '#ffffff' : '#1d2647';
	c.font = "128px 'Lotteria Chab', sans-serif";
	c.fillText('내 트리에', W / 2, 330);
	c.fillText('편지를 달아줘', W / 2, 474);
	c.font = `600 46px ${getComputedStyle(document.body).fontFamily}`;
	c.fillText('링크로 들어와서 익명으로 달아 줘', W / 2, 1690);

	const blob = await new Promise<Blob | null>((r) => canvas.toBlob(r, 'image/png'));
	if (!blob) throw new Error('story image');
	return new File([blob], 'landy-tree.png', { type: 'image/png' });
}
