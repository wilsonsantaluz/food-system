// Resolução central entre o canal comercial da comanda e o canal do cardápio (`menu-view`).
// O domínio atual só publica cardápios para `salon` e `delivery`; balcão e retirada usam o
// cardápio do salão nesta fase. Nenhum componente do PDV fixa o canal diretamente.
export type MenuChannel = "salon" | "delivery";
export type OrderChannel = "salon" | "counter" | "pickup" | "delivery";

const menuChannelByOrderChannel: Record<OrderChannel, MenuChannel> = {
  salon: "salon",
  counter: "salon",
  pickup: "salon",
  delivery: "delivery",
};

export function menuChannelForOrderChannel(channel: OrderChannel): MenuChannel {
  return menuChannelByOrderChannel[channel];
}

/** Configuração inicial do PDV. A evolução para retirada/delivery pode trocar o canal aqui. */
export const pdvOrderChannel: OrderChannel = "counter";

export function pdvCatalogChannel(): { orderChannel: OrderChannel; menuChannel: MenuChannel } {
  return { orderChannel: pdvOrderChannel, menuChannel: menuChannelForOrderChannel(pdvOrderChannel) };
}
