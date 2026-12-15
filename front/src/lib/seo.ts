// エリア別ページ（/area/<slug>）とページごとのタイトル・説明文。
// vite.config.ts のビルド時HTML生成からも使うため、ブラウザAPIに依存しないこと
export const SITE_URL = "https://poker-search.vercel.app";
export const SITE_NAME = "ポーカートナメ検索";

export const AREA_SLUGS: Record<string, string> = {
  六本木: "roppongi",
  渋谷: "shibuya",
  新宿: "shinjuku",
  秋葉原: "akihabara",
  新橋: "shimbashi",
  赤坂: "akasaka",
  中野: "nakano",
  上野: "ueno",
  池袋: "ikebukuro",
};

const ALL_AREAS_TEXT = Object.keys(AREA_SLUGS).join("・");

export function areaPath(area: string | null): string {
  const slug = area && AREA_SLUGS[area];
  return slug ? `/area/${slug}` : "/";
}

export function areaFromPath(pathname: string): string | null {
  const m = pathname.match(/^\/area\/([a-z]+)\/?$/);
  if (!m) return null;
  return Object.keys(AREA_SLUGS).find((a) => AREA_SLUGS[a] === m[1]) ?? null;
}

export function pageTitle(area: string | null): string {
  return area
    ? `${area}のポーカートーナメント一覧（今日・明日）｜${SITE_NAME}`
    : `${SITE_NAME}｜今日・明日の東京ポーカートーナメント一覧`;
}

export function pageDescription(area: string | null): string {
  return area
    ? `${area}周辺のアミューズメントポーカー店で今日・明日開催されるトーナメントを一覧で検索。参加費・賞金・倍率・レイトレジ締切で絞り込めます。1日2回更新。`
    : `東京（${ALL_AREAS_TEXT}）のアミューズメントポーカー店で今日・明日開催されるトーナメントを一覧で検索。参加費・賞金・倍率・レイトレジ締切で絞り込めます。1日2回更新。`;
}

export function pageHeading(area: string | null): string {
  return area ? `${area}のポーカートーナメント` : SITE_NAME;
}

export function pageLead(area: string | null): string {
  return area
    ? `${area}周辺のアミューズメントポーカー店で今日・明日開催されるポーカートーナメントの一覧です。`
    : "東京のアミューズメントポーカー店で今日・明日開催されるポーカートーナメントを一覧で検索できるサイトです。";
}
