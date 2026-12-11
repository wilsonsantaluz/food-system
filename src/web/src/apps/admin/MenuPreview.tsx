import { useEffect, useMemo, useState } from "react";
import { Button, Dialog, DialogActions, DialogContent, DialogTitle, Typography } from "@mui/material";
import { useQueries } from "@tanstack/react-query";
import type { ResourceRow } from "../../shared/api/admin";
import type { TabletMenu, TabletMenuItem } from "../../features/menu/api";
import { MenuView } from "../tablet/MenuPage";
import { useOperationsAuth } from "../operations/AuthContext";
import { adminApi } from "./adminApi";
import { text } from "./catalogData";
import { sizeLines, priceSummary } from "./montarCardapio";
import type { Channel } from "./montarCardapio";

/** Fotos dos produtos como URLs locais (o conteúdo exige Bearer); revoga ao fechar. */
function useProductImageUrls(productIds: string[], enabled: boolean): Map<string, string> {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const companyId = auth.selected?.company.id ?? "";
  const lists = useQueries({
    queries: productIds.map(id => ({
      queryKey: ["admin-product-images", companyId, id],
      queryFn: () => adminApi.productImages(token, companyId, id),
      enabled: enabled && Boolean(token) && Boolean(companyId), staleTime: 5 * 60_000,
    })),
  });
  const imageIds = lists.map((query, index) => [productIds[index], query.data?.[0]?.id] as const)
    .filter((entry): entry is readonly [string, string] => Boolean(entry[1]));
  const signature = imageIds.map(([, image]) => image).join(",");
  const [urls, setUrls] = useState<Map<string, string>>(new Map());
  useEffect(() => {
    let active = true;
    const created: string[] = [];
    void Promise.all(imageIds.map(async ([productId, imageId]) => {
      try {
        const blob = await adminApi.productImageContent(token, companyId, imageId);
        const url = URL.createObjectURL(blob);
        created.push(url);
        return [productId, url] as const;
      } catch { return null; }
    })).then(entries => {
      if (!active) { created.forEach(url => URL.revokeObjectURL(url)); return; }
      setUrls(new Map(entries.filter((entry): entry is readonly [string, string] => entry !== null)));
    });
    return () => { active = false; created.forEach(url => URL.revokeObjectURL(url)); };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [signature, token, companyId]);
  return urls;
}

/**
 * Prévia do cardápio como o cliente vê no tablet: reutiliza o MenuView do tablet (categorias laterais, busca,
 * cartões com foto, composição e preço) alimentado pelos dados do Menu Builder. Itens sem preço ou
 * indisponíveis não aparecem, como no cardápio real.
 */
export function MenuPreview({ menuName, channel, categories, products, entries, sizes, prices, onClose }: {
  menuName: string; channel: Channel;
  categories: ResourceRow[]; products: ResourceRow[]; entries: ResourceRow[];
  sizes: ResourceRow[]; prices: ResourceRow[]; onClose: () => void;
}) {
  const now = new Date().toISOString().slice(0, 19) + "Z";
  const [category, setCategory] = useState<string | null>(null);
  const [search, setSearch] = useState("");
  const byProduct = useMemo(() => new Map(entries.map(entry => [String(entry.product_id), entry])), [entries]);
  const sold = useMemo(() => products
    .filter(product => byProduct.get(product.id)?.available !== false)
    .map(product => ({ product, summary: priceSummary(sizes, prices, product.id, channel, now) }))
    .filter(({ summary }) => summary.cents !== null)
    .sort((a, b) => Number(byProduct.get(a.product.id)?.position ?? 0) - Number(byProduct.get(b.product.id)?.position ?? 0)),
  [products, byProduct, sizes, prices, channel, now]);
  // O tablet agrupa por nome da categoria: o nome real (sem o sufixo de desambiguação da administração).
  const categoryNames = useMemo(() => new Map(categories.map(row => [row.id, text(row, "name")])), [categories]);
  const hidden = products.length - sold.length;
  const images = useProductImageUrls(sold.map(({ product }) => product.id), true);

  const menu = useMemo<TabletMenu>(() => {
    const items: TabletMenuItem[] = sold.map(({ product, summary }) => {
      const lines = sizeLines(sizes, prices, product.id, channel, now);
      return {
        product_id: product.id, code: text(product, "code"), description: text(product, "description"),
        category: categoryNames.get(text(product, "category_id")) ?? "", unit: "", available: true,
        amount_cents: summary.cents, image_url: images.get(product.id) ?? null,
        composition: text(product, "composition") || null, has_sizes: lines.length > 0,
        sizes: lines.flatMap(line => line.price ? [{ id: line.size.id, name: text(line.size, "name"), code: null,
          amount_cents: Number(line.price.amount_cents) }] : []),
      };
    });
    const used = new Set(items.map(item => item.category));
    return { at: now, currency: "BRL", items,
      categories: [...new Set(categories.map(row => text(row, "name")))].filter(name => used.has(name)) };
  }, [sold, sizes, prices, channel, now, categoryNames, categories, images]);

  return <Dialog open onClose={onClose} fullWidth maxWidth="lg" aria-labelledby="preview-title"
    PaperProps={{ sx: { height: "min(860px, 92vh)" } }}>
    <DialogTitle id="preview-title" sx={{ fontWeight: 600 }}>
      Prévia · {menuName}
      <Typography component="div" color="text.secondary" sx={{ fontSize: 13, fontWeight: 400 }}>
        Como o cliente vê no tablet.{hidden > 0 ? ` ${hidden} item(ns) sem preço ou indisponível(is) não aparecem.` : ""}
      </Typography>
    </DialogTitle>
    <DialogContent dividers sx={{ bgcolor: "background.default" }}>
      <MenuView menu={menu} category={category} search={search} onCategory={setCategory} onSearch={setSearch}
        onSelect={() => undefined} stickyOffset={0} />
    </DialogContent>
    <DialogActions><Button onClick={onClose}>Fechar</Button></DialogActions>
  </Dialog>;
}
