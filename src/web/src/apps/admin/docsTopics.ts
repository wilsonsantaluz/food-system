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
    title: "Do produto ao cardápio",
    summary: "Cadastro em quatro etapas, personalização e montagem com prévia.",
    // Vídeo histórico removido; novo piloto aguarda aprovação e publicação.
    sections: [
      { heading: "1. Dados do produto", steps: [
        "Em Catálogo > Produtos, abra Novo produto. Informe Código, Nome, Categoria e Unidade.",
        "Preencha a Descrição comercial e selecione a imagem nesta etapa; no produto novo, ela será enviada ao salvar.",
        "Confira Ativo, Exige preparo na cozinha e a prévia do produto ao lado."] },
      { heading: "2. Preços e tamanhos", steps: [
        "Escolha Preço único ou Tamanhos (variantes) no próprio assistente.",
        "Informe valores de Salão e Delivery por produto ou tamanho. Os preços pertencem à filial; produto e tamanhos à empresa."] },
      { heading: "3. Personalização", steps: [
        "Pesquise e vincule uma pergunta existente ou use Criar pergunta.",
        "No painel lateral, configure Pergunta, Resposta obrigatória, Mínimo, Máximo e opções com Adicional.",
        "Configurações avançadas incluem quantidades e cálculo do preço. Salvar pergunta já grava pergunta e opções.",
        "Editar pergunta compartilhada afeta seus produtos. Use Salvar como cópia para alteração exclusiva, quando disponível."] },
      { heading: "4. Publicação", steps: [
        "Selecione os cardápios da filial. O canal exige preço para habilitar a publicação.",
        "Confira a prévia e clique em Salvar. A gravação ocorre em sequência: revise o resultado e eventuais falhas parciais."] },
      { heading: "5. Montar cardápio", steps: [
        "Na aba Cardápios, selecione o cardápio, navegue por categorias e use Buscar item.",
        "Criar produto abre o mesmo assistente; Adicionar produto vincula um cadastro existente.",
        "Disponível controla a disponibilidade neste cardápio; Subir e Descer ajustam a ordem na categoria.",
        "Desvincular remove apenas a associação, preservando produto, preços e perguntas."] },
      { heading: "6. Prévia do cardápio", steps: [
        "Confira categorias, imagens, descrição comercial e preços na apresentação do tablet.",
        "Itens indisponíveis ou sem preço não aparecem na prévia. Esta conferência não envia pedidos."] },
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
