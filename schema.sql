-- ポケカ価格比較システム schema (Supabase SQL Editorで実行)
create table if not exists public.items(
 id uuid primary key default gen_random_uuid(),
 name text not null, category text, quantity int default 0, code text, condition text,
 grade text, is_psa boolean default false, set_name text, image_url text,
 mercari_price int, shop_min int, shop_max int, shop_name text,
 price_6m int, price_3m int, verdict text, source text, checked_at date, notes text,
 updated_by text, updated_at timestamptz default now()
);
create table if not exists public.store_prices(
 id uuid primary key default gen_random_uuid(),
 item_id uuid references public.items(id) on delete cascade,
 store_name text not null, buy_price int, checked_at date default current_date,
 source text, updated_by text, updated_at timestamptz default now()
);
create table if not exists public.sales(
 id uuid primary key default gen_random_uuid(),
 item_id uuid references public.items(id) on delete set null,
 item_name text, quantity int default 1, amount int, channel text, sold_at date default current_date,
 receipt_url text, notes text, updated_by text, created_at timestamptz default now()
);
create table if not exists public.activity(
 id uuid primary key default gen_random_uuid(),
 actor text, action text, detail text, created_at timestamptz default now()
);
alter table public.items enable row level security;
alter table public.store_prices enable row level security;
alter table public.sales enable row level security;
alter table public.activity enable row level security;
do $$ declare t text; begin
 foreach t in array array['items','store_prices','sales','activity'] loop
  execute format('drop policy if exists family_all on public.%I',t);
  execute format('create policy family_all on public.%I for all to authenticated using(true) with check(true)',t);
 end loop;
end $$;

-- 2026-12-14追加：カードショップ一覧・買取表写真（Supabase SQL Editorで実行が必要）
create table if not exists public.stores(
 id uuid primary key default gen_random_uuid(),
 name text not null unique, area text, station text, memo text,
 updated_by text, updated_at timestamptz default now()
);
alter table public.store_prices add column if not exists photo_url text;
alter table public.stores enable row level security;
drop policy if exists family_all on public.stores;
create policy family_all on public.stores for all to authenticated using(true) with check(true);

-- レシート写真：sales.receipt_url に縮小JPEG(data URL)またはStorage公開URLを保存。
-- Supabase Storageを使う場合はバケット receipts を作成し、authenticated のみ読み書き可のポリシーを付ける。

-- 2026-12-14追加：目安箱（家族からの機能追加・修正要望）
-- Supabase SQL Editorで実行し、Data APIのExposed tablesに public.requests を追加すること。
-- 未実行でもサイトは activity テーブル（action='目安箱'）へフォールバック保存する。
create table if not exists public.requests(
 id uuid primary key default gen_random_uuid(),
 name text, body text not null,
 created_at timestamptz default now()
);
alter table public.requests enable row level security;
drop policy if exists family_all on public.requests;
create policy family_all on public.requests for all to authenticated using(true) with check(true);

-- 2026-12-16追加：購入・出費は売上と別表示
-- 出費は sales に item_name='【出費】…'、amount=マイナス金額、notes='[出費]…' で記録し、
-- フロント側で売上集計（分類別・売却先別・月別・シングル内訳）から除外して
-- 「購入・出費合計」として別列表示する。既存の仮登録（福袋-15,000円）もこの形で出費へ移行表示される。
