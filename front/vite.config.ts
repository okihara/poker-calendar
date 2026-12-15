import { defineConfig, type Plugin } from "vite";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";
import { AREA_SLUGS, SITE_URL, areaPath, pageDescription, pageHeading, pageLead, pageTitle } from "./src/lib/seo";

const AREAS = Object.keys(AREA_SLUGS);

// JS 実行前に読める説明文（#root の中身。React のマウントで置き換わる）
function seoBody(area: string | null): string {
  const links = AREAS.map((a) => `<li><a href="${areaPath(a)}">${a}のポーカートーナメント</a></li>`).join("");
  return `
    <header>
      <h1>${pageHeading(area)}</h1>
      <p>${pageLead(area)}</p>
    </header>
    <main>
      <h2>できること</h2>
      <ul>
        <li>今日・明日のトーナメントを開始時刻順・賞金倍率順・レイトレジ締切が近い順に表示</li>
        <li>参加費・賞金総額・倍率（賞金 ÷ 参加費）・サテライトかどうかを表示</li>
        <li>バイイン1万円以上のハイローラーだけを表示</li>
        <li>お気に入りの店を上にまとめて表示</li>
      </ul>
      <p>情報は1日2回更新しています。</p>
      <nav>
        <h2>エリア別のトーナメント</h2>
        <ul>${area ? `<li><a href="/">東京のすべてのエリア</a></li>` : ""}${links}</ul>
      </nav>
    </main>
    <noscript>このサイトを表示するには JavaScript を有効にしてください。</noscript>
  `;
}

const escapeAttr = (s: string) => s.replace(/&/g, "&amp;").replace(/"/g, "&quot;");

// index.html の head（タイトル・説明・canonical・OGP）と #root の説明文をページごとに差し替える
function pageHtml(html: string, area: string | null): string {
  const url = SITE_URL + areaPath(area);
  const title = pageTitle(area);
  const desc = escapeAttr(pageDescription(area));
  return html
    .replace(/<title>[^<]*<\/title>/, `<title>${title}</title>`)
    .replace(/(<meta name="description" content=")[^"]*/, `$1${desc}`)
    .replace(/(<meta property="og:description" content=")[^"]*/, `$1${desc}`)
    .replace(/(<meta property="og:title" content=")[^"]*/, `$1${escapeAttr(title)}`)
    .replace(/(<link rel="canonical" href=")[^"]*/, `$1${url}`)
    .replace(/(<meta property="og:url" content=")[^"]*/, `$1${url}`)
    .replace("<!--seo-body-->", seoBody(area));
}

// エリア別ページ（area/<slug>.html → vercel.json の cleanUrls で /area/<slug>）と sitemap.xml を出力する
function seoPages(): Plugin {
  return {
    name: "seo-pages",
    enforce: "post",
    // 開発サーバーではここで、ビルドでは generateBundle でまとめて差し替える
    transformIndexHtml: (html, ctx) => (ctx.server ? pageHtml(html, null) : html),
    generateBundle(_, bundle) {
      const index = bundle["index.html"];
      if (!index || index.type !== "asset") return;
      const base = String(index.source);
      index.source = pageHtml(base, null);
      for (const area of AREAS) {
        this.emitFile({ type: "asset", fileName: `area/${AREA_SLUGS[area]}.html`, source: pageHtml(base, area) });
      }
      const urls = [null, ...AREAS]
        .map((a) => `  <url>\n    <loc>${SITE_URL}${areaPath(a)}</loc>\n    <changefreq>daily</changefreq>\n  </url>`)
        .join("\n");
      this.emitFile({
        type: "asset",
        fileName: "sitemap.xml",
        source: `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls}\n</urlset>\n`,
      });
    },
  };
}

export default defineConfig({
  plugins: [react(), tailwindcss(), seoPages()],
  server: { port: 5173 },
});
