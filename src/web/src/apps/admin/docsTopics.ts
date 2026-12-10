/** Tópicos do menu Docs do console. Texto estático: nada aqui depende da API. */

/** Pasta pública dos vídeos (servidor de releases). O vídeo não vai no instalador. */
export const DOCS_VIDEO_BASE = "https://santaluz.ddns.net/rhemalice-food/docs";

export type DocsSection = { heading: string; steps: string[] };

export type DocsTopic = {
  id: string;
  title: string;
  summary: string;
  /** Nome do arquivo em DOCS_VIDEO_BASE; ausente = tópico só de texto. */
  video?: { file: string; duration: string };
  sections: DocsSection[];
};

export const docsTopics: DocsTopic[] = [
  {
    id: "cadastro-cardapio",
    title: "Do produto ao cardápio no tablet",
    summary: "Produto, tamanhos, preços, perguntas e cardápio, até o pedido no tablet.",
    video: { file: "tutorial-cadastro-cardapio.mp4", duration: "2 min 46 s" },
    sections: [
      { heading: "1. Produto (Catálogo > Produtos)", steps: [
        "Novo produto: código, descrição, categoria e unidade.",
        "A composição aparece para o cliente no tablet.",
        "Salve; a foto é enviada depois, no próprio produto ou em Catálogo > Imagens."] },
      { heading: "2. Tamanhos (Catálogo > Tamanhos do produto)", steps: [
        "Um tamanho por linha (Individual, Médio, Família...), com a ordem de exibição.",
        "Dê nomes que não repitam os de outro produto: a lista de preços não filtra por produto.",
        "Produto com tamanhos exige escolher um tamanho em toda venda."] },
      { heading: "3. Preços (Catálogo > Preços)", steps: [
        "Um preço por tamanho e por canal (Salão e Delivery), com início de vigência.",
        "Sem preço vigente, o tamanho não aparece no tablet."] },
      { heading: "4. Perguntas e opções (Complementos, Opções, Perguntas do produto)", steps: [
        "Complementos: a pergunta, com mínimo e máximo de respostas e o cálculo do preço.",
        "Opções: as respostas, cada uma com adicional opcional.",
        "Perguntas do produto: liga a pergunta ao produto; cada pergunta vira uma etapa no tablet."] },
      { heading: "5. Cardápio (Catálogo > Itens do cardápio ou Montar cardápio)", steps: [
        "Inclua o produto no cardápio do canal e ligue \"Disponível no cardápio\".",
        "Montar cardápio reúne descrição, tamanhos, preços, perguntas e cardápios numa tela só."] },
      { heading: "6. Tablet (Salão > Terminais)", steps: [
        "Gere o código de pareamento do terminal; ele vale uma vez.",
        "No tablet: código, PIN do garçom e mesa. O produto aparece com tamanho, perguntas e total."] },
    ],
  },
  {
    id: "onde-cadastrar",
    title: "Onde cadastrar o cardápio: Web e Desktop",
    summary: "O cadastro do cardápio é feito só no console web.",
    sections: [
      { heading: "Resumo", steps: [
        "Produtos, tamanhos, preços, perguntas e cardápios são cadastrados no console web (Catálogo).",
        "No Desktop, as telas de Catálogo e Cardápios estão desativadas e mostram um aviso.",
        "O Desktop continua lançando itens nos pedidos, com uma linha por tamanho."] },
    ],
  },
];
