// Cadastros declarativos exibidos no console. O contrato vem do servidor
// (TResourceCatalog); aqui só descrevemos rótulos, campos e colunas.
import type { ResourceScope } from "../../shared/api/admin";

export type FieldKind =
  | "text" | "digits" | "integer" | "money" | "quantity" | "boolean" | "choice" | "reference"
  | "datetime" | "percent";

export type FieldDef = {
  name: string;
  label: string;
  kind: FieldKind;
  required?: boolean;
  maxLength?: number;
  min?: number;
  max?: number;
  options?: Array<{ value: string; label: string }>;
  reference?: {
    route: string; scope: ResourceScope; labelField?: string;
    /** Lista só as linhas cujo `rowField` é igual ao valor do campo `formField` deste formulário (ex.: tamanhos do produto). */
    dependsOn?: { rowField: string; formField: string };
  };
  helper?: string;
  placeholder?: string;
  /** Hora assumida quando só o dia é escolhido (kind "datetime"). */
  defaultTime?: string;
};

export type ResourceDef = {
  key: string;
  route: string;
  scope: ResourceScope;
  title: string;
  singular: string;
  /** Concordância de gênero nos textos ("Nova região"). */
  feminine?: boolean;
  description: string;
  permission: string;
  searchPlaceholder?: string;
  sort?: string;
  fields: FieldDef[];
  /** Campos exibidos na grade, na ordem. */
  columns: string[];
};

const channels = [
  { value: "salon", label: "Salão" },
  { value: "delivery", label: "Delivery" },
];

const stockModes = [
  { value: "none", label: "Sem controle" },
  { value: "direct", label: "Baixa direta" },
  { value: "recipe", label: "Por ficha técnica" },
  { value: "batch", label: "Produção em lote" },
];

function reference(route: string, scope: ResourceScope = "company"): FieldDef["reference"] {
  return { route, scope };
}

export const resourceDefs: ResourceDef[] = [
  {
    key: "financial-categories", route: "financial-categories", scope: "company",
    permission: "financial_categories",
    title: "Categorias de contas", singular: "categoria de contas", feminine: true,
    description: "Classificam as contas a pagar e a receber. Há dois níveis: principal e subcategoria.",
    searchPlaceholder: "Buscar categoria…", sort: "name",
    fields: [
      { name: "name", label: "Nome", kind: "text", required: true, maxLength: 80 },
      { name: "kind", label: "Tipo", kind: "choice", required: true,
        options: [{ value: "expense", label: "Despesa" }, { value: "income", label: "Receita" }] },
      { name: "parent_id", label: "Subcategoria de", kind: "reference",
        reference: { route: "financial-categories", scope: "company", labelField: "name" },
        helper: "Vazio para uma categoria principal." },
      { name: "dre_group", label: "Grupo do DRE", kind: "choice",
        helper: "Obrigatório na principal; a subcategoria herda.",
        options: [{ value: "operating", label: "Operacional" }, { value: "financial", label: "Financeiro" },
          { value: "tax", label: "Impostos" }, { value: "income_tax", label: "IR/CSLL" },
          { value: "other", label: "Outros" }] },
      { name: "position", label: "Ordem", kind: "integer", min: 0, max: 9999 },
    ],
    columns: ["name", "kind", "parent_id", "dre_group"],
  },
  {
    key: "card-fee-rules", route: "card-fee-rules", scope: "company", permission: "card_fee_rules",
    title: "Taxas e prazos", singular: "taxa", feminine: true,
    description: "Taxa e prazo de depósito de cartão, Pix e vales, usados nas contas a receber.",
    searchPlaceholder: "Buscar bandeira ou adquirente…",
    fields: [
      { name: "payment_method_id", label: "Forma de pagamento", kind: "reference", required: true,
        reference: { route: "payment-methods", scope: "company", labelField: "description" } },
      { name: "min_installments", label: "De parcelas", kind: "integer", required: true, min: 1, max: 99 },
      { name: "max_installments", label: "Até parcelas", kind: "integer", required: true, min: 1, max: 99 },
      { name: "fee_bps", label: "Taxa (%)", kind: "percent", required: true },
      { name: "days", label: "Dias para receber", kind: "integer", required: true, min: 0, max: 400 },
      { name: "brand", label: "Bandeira", kind: "text", maxLength: 30,
        helper: "Vazio vale para qualquer bandeira." },
      { name: "acquirer", label: "Adquirente", kind: "text", maxLength: 40,
        helper: "Vazio vale para qualquer adquirente." },
      { name: "valid_from", label: "Vale a partir de", kind: "datetime", defaultTime: "12:00" },
      { name: "valid_until", label: "Vale até", kind: "datetime", defaultTime: "12:00" },
    ],
    columns: ["payment_method_id", "min_installments", "max_installments", "fee_bps", "days", "brand"],
  },
  {
    key: "products", route: "products", scope: "company", permission: "catalog",
    title: "Produtos", singular: "produto",
    description: "Itens vendidos e insumos da empresa, compartilhados pelas filiais.",
    searchPlaceholder: "Buscar por código ou descrição…", sort: "code",
    fields: [
      { name: "code", label: "Código", kind: "text", required: true, maxLength: 30 },
      { name: "description", label: "Descrição", kind: "text", required: true, maxLength: 160 },
      { name: "category_id", label: "Categoria", kind: "reference", required: true,
        reference: reference("categories") },
      { name: "unit_id", label: "Unidade", kind: "reference", required: true,
        reference: reference("units") },
      { name: "composition", label: "Composição", kind: "text", maxLength: 500,
        helper: "Ingredientes ou descrição mostrados ao cliente no cardápio digital." },
      { name: "requires_preparation", label: "Exige preparo", kind: "boolean",
        helper: "Envia o item à produção mesmo sem setor mapeado." },
    ],
    columns: ["code", "description", "category_id", "unit_id", "requires_preparation"],
  },
  {
    key: "product-sizes", route: "product-sizes", scope: "company", permission: "catalog",
    title: "Tamanhos do produto", singular: "tamanho",
    description: "Tamanhos de um produto (Pequena, Grande...). O preço de cada tamanho é cadastrado em Preços.",
    searchPlaceholder: "Buscar tamanho…", sort: "product_id",
    fields: [
      { name: "product_id", label: "Produto", kind: "reference", required: true,
        reference: reference("products") },
      { name: "name", label: "Nome", kind: "text", required: true, maxLength: 40 },
      { name: "code", label: "Código", kind: "text", maxLength: 30 },
      { name: "position", label: "Ordem", kind: "integer", min: 0, max: 9999 },
    ],
    columns: ["product_id", "name", "code", "position"],
  },
  {
    key: "categories", route: "categories", scope: "company", permission: "catalog",
    title: "Categorias", singular: "categoria", feminine: true,
    description: "Agrupam produtos no cardápio e direcionam a produção por setor.",
    searchPlaceholder: "Buscar categoria…", sort: "position",
    fields: [
      { name: "name", label: "Nome", kind: "text", required: true, maxLength: 80 },
      { name: "position", label: "Ordem", kind: "integer", min: 0, max: 9999 },
    ],
    columns: ["name", "position"],
  },
  {
    key: "units", route: "units", scope: "company", permission: "catalog",
    title: "Unidades", singular: "unidade", feminine: true,
    description: "Unidades de medida usadas por produtos, conversões e fichas técnicas.",
    searchPlaceholder: "Buscar unidade…", sort: "code",
    fields: [
      { name: "code", label: "Código", kind: "text", required: true, maxLength: 10,
        placeholder: "UN, KG, L…" },
      { name: "description", label: "Descrição", kind: "text", required: true, maxLength: 60 },
    ],
    columns: ["code", "description"],
  },
  {
    key: "staff-roles", route: "staff-roles", scope: "company", permission: "staff_roles",
    title: "Funções da equipe", singular: "função", feminine: true,
    description: "O que cada pessoa é no restaurante (garçom, caixa, cozinha…). O perfil define o que ela pode " +
      "fazer; a função define como aparece nos relatórios e se recebe comissão.",
    searchPlaceholder: "Buscar função…", sort: "name",
    fields: [
      { name: "code", label: "Código", kind: "text", required: true, maxLength: 20,
        placeholder: "waiter", helper: "Sem espaços. Identifica a função nos relatórios." },
      { name: "name", label: "Nome", kind: "text", required: true, maxLength: 80 },
      { name: "commissioned", label: "Recebe comissão", kind: "boolean" },
      { name: "commission_bps", label: "Comissão (%)", kind: "percent",
        helper: "Só vale quando recebe comissão; 10% = 10,00." },
    ],
    columns: ["name", "code", "commissioned", "commission_bps"],
  },
  {
    key: "option-groups", route: "option-groups", scope: "company", permission: "catalog",
    title: "Complementos", singular: "pergunta", feminine: true,
    description: "Perguntas e grupos de opções apresentados ao montar um item.",
    searchPlaceholder: "Buscar pergunta…", sort: "question",
    fields: [
      { name: "question", label: "Pergunta", kind: "text", required: true, maxLength: 160 },
      { name: "min_answers", label: "Mínimo de respostas", kind: "integer", min: 0, max: 100 },
      { name: "max_answers", label: "Máximo de respostas", kind: "integer", required: true,
        min: 1, max: 100 },
      { name: "min_quantity", label: "Quantidade mínima", kind: "integer", min: 0, max: 9999 },
      { name: "max_quantity", label: "Quantidade máxima", kind: "integer", required: true,
        min: 1, max: 9999 },
      { name: "pricing", label: "Cálculo do preço", kind: "choice", required: true,
        options: [{ value: "additional", label: "Soma os adicionais" },
          { value: "average", label: "Média dos escolhidos" }] },
    ],
    columns: ["question", "min_answers", "max_answers", "pricing"],
  },
  {
    key: "option-group-items", route: "option-group-items", scope: "company", permission: "catalog",
    title: "Opções", singular: "opção", feminine: true,
    description: "Alternativas de cada pergunta de complemento.",
    searchPlaceholder: "Buscar opção…", sort: "description",
    fields: [
      { name: "option_group_id", label: "Pergunta", kind: "reference", required: true,
        reference: reference("option-groups") },
      { name: "product_id", label: "Produto vinculado", kind: "reference",
        reference: reference("products") },
      { name: "description", label: "Descrição", kind: "text", required: true, maxLength: 160 },
      { name: "additional_cents", label: "Adicional", kind: "money" },
      { name: "included", label: "Incluída por padrão", kind: "boolean" },
      { name: "position", label: "Ordem", kind: "integer", min: 0, max: 9999 },
    ],
    columns: ["description", "option_group_id", "additional_cents", "included"],
  },
  {
    key: "product-option-groups", route: "product-option-groups", scope: "company",
    permission: "catalog",
    title: "Perguntas do produto", singular: "pergunta", feminine: true,
    description: "Perguntas de complemento vinculadas a cada produto.",
    searchPlaceholder: "Buscar vínculo…", sort: "product_id",
    fields: [
      { name: "product_id", label: "Produto", kind: "reference", required: true,
        reference: reference("products") },
      { name: "option_group_id", label: "Pergunta", kind: "reference", required: true,
        reference: reference("option-groups") },
      { name: "position", label: "Ordem", kind: "integer", min: 0, max: 9999 },
    ],
    columns: ["product_id", "option_group_id", "position"],
  },
  {
    key: "prices", route: "prices", scope: "establishment", permission: "prices",
    title: "Preços", singular: "preço",
    description: "Preço vigente por produto, canal e período.",
    searchPlaceholder: "Buscar preço…", sort: "product_id",
    fields: [
      { name: "product_id", label: "Produto", kind: "reference", required: true,
        reference: reference("products") },
      { name: "size_id", label: "Tamanho", kind: "reference", reference: { route: "product-sizes", scope: "company", dependsOn: { rowField: "product_id", formField: "product_id" } },
        helper: "Só para produto com tamanhos: um preço por tamanho. Vazio = preço único." },
      { name: "channel", label: "Canal", kind: "choice", required: true, options: channels },
      { name: "valid_from", label: "Vigente desde", kind: "datetime", required: true },
      { name: "valid_until", label: "Vigente até", kind: "datetime", defaultTime: "23:59",
        helper: "Opcional. Ao vencer, o preço deixa de valer." },
      { name: "amount_cents", label: "Valor", kind: "money", required: true },
    ],
    columns: ["product_id", "size_id", "channel", "amount_cents", "valid_from", "valid_until"],
  },
  {
    key: "delivery-zones", route: "delivery-zones", scope: "establishment",
    permission: "delivery_zones",
    title: "Regiões de entrega", singular: "região", feminine: true,
    description: "Taxa e prazo por região; obrigatórias nos pedidos de entrega.",
    searchPlaceholder: "Buscar região…", sort: "description",
    fields: [
      { name: "description", label: "Nome da região", kind: "text", required: true, maxLength: 80 },
      { name: "fee_cents", label: "Taxa de entrega", kind: "money", required: true },
      { name: "estimated_minutes", label: "Prazo estimado (min)", kind: "integer", min: 0, max: 1440 },
    ],
    columns: ["description", "fee_cents", "estimated_minutes"],
  },
  {
    key: "menus", route: "menus", scope: "establishment", permission: "menus",
    title: "Cardápios", singular: "cardápio",
    description: "Cardápios do salão e do delivery por filial.",
    searchPlaceholder: "Buscar cardápio…", sort: "name",
    fields: [
      { name: "name", label: "Nome", kind: "text", required: true, maxLength: 80 },
      { name: "channel", label: "Canal", kind: "choice", required: true, options: channels },
    ],
    columns: ["name", "channel"],
  },
  {
    key: "menu-items", route: "menu-items", scope: "establishment", permission: "menus",
    title: "Itens do cardápio", singular: "item",
    description: "Produtos que aparecem em cada cardápio da filial.",
    searchPlaceholder: "Buscar item…", sort: "position",
    fields: [
      { name: "menu_id", label: "Cardápio", kind: "reference", required: true,
        reference: reference("menus", "establishment") },
      { name: "product_id", label: "Produto", kind: "reference", required: true,
        reference: reference("products") },
      { name: "position", label: "Ordem", kind: "integer", min: 0, max: 9999 },
      { name: "available", label: "Disponível no cardápio", kind: "boolean" },
    ],
    columns: ["product_id", "menu_id", "position", "available"],
  },
  {
    key: "product-availability", route: "product-availability", scope: "establishment",
    permission: "availability",
    title: "Disponibilidade", singular: "disponibilidade", feminine: true,
    description: "Liga ou desliga um produto nesta filial sem alterar o cadastro.",
    searchPlaceholder: "Buscar disponibilidade…", sort: "product_id",
    fields: [
      { name: "product_id", label: "Produto", kind: "reference", required: true,
        reference: reference("products") },
      { name: "available", label: "Disponível", kind: "boolean", required: true },
    ],
    columns: ["product_id", "available"],
  },
  {
    key: "rooms", route: "rooms", scope: "establishment", permission: "floor",
    title: "Ambientes", singular: "ambiente",
    description: "Salões e áreas físicas onde as mesas ficam.",
    searchPlaceholder: "Buscar ambiente…", sort: "position",
    fields: [
      { name: "name", label: "Nome", kind: "text", required: true, maxLength: 80 },
      { name: "position", label: "Ordem", kind: "integer", min: 0, max: 9999 },
    ],
    columns: ["name", "position"],
  },
  {
    key: "tab-cards", route: "tab-cards", scope: "establishment", permission: "floor",
    title: "Cartões de comanda", singular: "cartão de comanda",
    description: "Cartões impressos entregues ao cliente. O código identifica a comanda do pedido até o pagamento; "
      + "depois de pago, o cartão volta ao caixa e fica livre. Maiúsculas, espaços e zeros à esquerda não importam.",
    searchPlaceholder: "Buscar cartão…", sort: "code",
    fields: [
      { name: "code", label: "Código", kind: "text", required: true, maxLength: 20, placeholder: "REST-001" },
    ],
    columns: ["code"],
  },
  {
    key: "tables", route: "tables", scope: "establishment", permission: "floor",
    title: "Mesas", singular: "mesa", feminine: true,
    description: "Mesas e identificadores usados no salão e no QR Code.",
    searchPlaceholder: "Buscar mesa…", sort: "identification",
    fields: [
      { name: "room_id", label: "Ambiente", kind: "reference", required: true,
        reference: reference("rooms", "establishment") },
      { name: "identification", label: "Identificação", kind: "text", required: true, maxLength: 20,
        placeholder: "M01" },
      { name: "capacity", label: "Lugares", kind: "integer", min: 1, max: 999 },
      { name: "position", label: "Ordem", kind: "integer", min: 0, max: 9999 },
    ],
    columns: ["identification", "room_id", "capacity"],
  },
  {
    key: "customers", route: "customers", scope: "company", permission: "customers",
    title: "Clientes", singular: "cliente",
    description: "Clientes da empresa; o documento é validado e único.",
    searchPlaceholder: "Buscar por nome, telefone ou documento…", sort: "name",
    fields: [
      { name: "name", label: "Nome", kind: "text", required: true, maxLength: 160 },
      { name: "phone", label: "Telefone", kind: "digits", maxLength: 13 },
      { name: "phone2", label: "Telefone alternativo", kind: "digits", maxLength: 13 },
      { name: "document", label: "CPF/CNPJ", kind: "digits", maxLength: 14,
        helper: "Somente dígitos, com dígitos verificadores válidos." },
      { name: "email", label: "E-mail", kind: "text", maxLength: 120 },
      { name: "credit_limit_cents", label: "Limite de crédito", kind: "money" },
      { name: "note", label: "Observação", kind: "text", maxLength: 250 },
    ],
    columns: ["name", "phone", "document", "credit_limit_cents"],
  },
  {
    key: "customer-addresses", route: "customer-addresses", scope: "company",
    permission: "customers",
    title: "Endereços de clientes", singular: "endereço",
    description: "Endereços de entrega vinculados aos clientes da empresa.",
    searchPlaceholder: "Buscar por rua…", sort: "street",
    fields: [
      { name: "customer_id", label: "Cliente", kind: "reference", required: true,
        reference: reference("customers") },
      { name: "zip_code", label: "CEP", kind: "digits", maxLength: 8 },
      { name: "street", label: "Rua", kind: "text", required: true, maxLength: 120 },
      { name: "number", label: "Número", kind: "text", maxLength: 10 },
      { name: "complement", label: "Complemento", kind: "text", maxLength: 60 },
      { name: "district", label: "Bairro", kind: "text", maxLength: 60 },
      { name: "city", label: "Cidade", kind: "text", required: true, maxLength: 60 },
      { name: "state", label: "UF", kind: "text", required: true, maxLength: 2 },
      { name: "reference", label: "Referência", kind: "text", maxLength: 120 },
      { name: "is_primary", label: "Endereço principal", kind: "boolean" },
    ],
    columns: ["street", "customer_id", "city", "is_primary"],
  },
  {
    key: "payment-methods", route: "payment-methods", scope: "company", permission: "payment_methods",
    title: "Formas de pagamento", singular: "forma de pagamento", feminine: true,
    description: "Formas aceitas no caixa e nos pedidos. Inative a que não for usada.",
    searchPlaceholder: "Buscar por código ou descrição…", sort: "position",
    fields: [
      { name: "code", label: "Código", kind: "text", required: true, maxLength: 10 },
      { name: "description", label: "Descrição", kind: "text", required: true, maxLength: 60 },
      { name: "fiscal_code", label: "Meio de pagamento (NFC-e)", kind: "choice", required: true,
        options: [["01", "Dinheiro"], ["02", "Cheque"], ["03", "Cartão de crédito"],
          ["04", "Cartão de débito"], ["05", "Crédito loja"], ["10", "Vale alimentação"],
          ["11", "Vale refeição"], ["12", "Vale presente"], ["13", "Vale combustível"],
          ["15", "Boleto"], ["16", "Depósito"], ["17", "Pix"], ["18", "Transferência ou carteira digital"],
          ["19", "Fidelidade ou crédito virtual"], ["20", "Pix estático"], ["21", "Crédito em loja"],
          ["22", "Pagamento eletrônico não informado"], ["90", "Sem pagamento"], ["99", "Outros"]]
          .map(([value, label]) => ({ value, label: `${value} - ${label}` })) },
      { name: "requires_reference", label: "Exige referência", kind: "boolean" },
      { name: "allows_change", label: "Permite troco", kind: "boolean" },
      { name: "on_account", label: "Venda fiado", kind: "boolean" },
      { name: "position", label: "Ordem", kind: "integer", required: true, min: 0, max: 9999 },
    ],
    columns: ["code", "description", "fiscal_code", "allows_change", "position"],
  },
  {
    key: "suppliers", route: "suppliers", scope: "company", permission: "suppliers",
    title: "Fornecedores", singular: "fornecedor",
    description: "Fornecedores da empresa; o documento (CPF/CNPJ) é único por empresa.",
    searchPlaceholder: "Buscar por nome, contato ou documento…", sort: "name",
    fields: [
      { name: "name", label: "Nome", kind: "text", required: true, maxLength: 160 },
      { name: "document", label: "CPF/CNPJ", kind: "digits", maxLength: 14,
        helper: "Somente dígitos (11 ou 14)." },
      { name: "email", label: "E-mail", kind: "text", maxLength: 120 },
      { name: "phone", label: "Telefone", kind: "digits", maxLength: 13 },
      { name: "contact_name", label: "Contato", kind: "text", maxLength: 160 },
      { name: "notes", label: "Observações", kind: "text", maxLength: 250 },
      { name: "zip_code", label: "CEP", kind: "digits", maxLength: 8 },
      { name: "street", label: "Rua", kind: "text", maxLength: 120 },
      { name: "number", label: "Número", kind: "text", maxLength: 10 },
      { name: "complement", label: "Complemento", kind: "text", maxLength: 60 },
      { name: "district", label: "Bairro", kind: "text", maxLength: 60 },
      { name: "city", label: "Cidade", kind: "text", maxLength: 60 },
      { name: "state", label: "UF", kind: "text", maxLength: 2, helper: "Sigla em maiúsculas, ex.: SP." },
    ],
    columns: ["name", "document", "phone", "city"],
  },
  {
    key: "production-sectors", route: "production-sectors", scope: "establishment",
    permission: "production_sectors",
    title: "Setores de produção", singular: "setor",
    description: "Setores do KDS e impressoras de produção.",
    searchPlaceholder: "Buscar setor…", sort: "name",
    fields: [
      { name: "name", label: "Nome", kind: "text", required: true, maxLength: 60 },
      { name: "printer_name", label: "Impressora (Windows)", kind: "text", maxLength: 120 },
      { name: "printer_host", label: "Host da impressora", kind: "text", maxLength: 120 },
      { name: "printer_port", label: "Porta", kind: "integer", min: 0, max: 65535 },
      { name: "paper_columns", label: "Colunas do papel", kind: "integer", min: 32, max: 64 },
      { name: "attention_minutes", label: "Atenção (min)", kind: "integer", min: 1, max: 1440 },
      { name: "critical_minutes", label: "Atraso crítico (min)", kind: "integer", min: 1, max: 1440 },
    ],
    columns: ["name", "printer_name", "paper_columns", "attention_minutes"],
  },
  {
    key: "stock-warehouses", route: "stock-warehouses", scope: "establishment",
    permission: "stock",
    title: "Depósitos", singular: "depósito",
    description: "Depósitos da filial; exatamente um é o padrão dos recebimentos.",
    searchPlaceholder: "Buscar depósito…", sort: "code",
    fields: [
      { name: "code", label: "Código", kind: "text", required: true, maxLength: 20 },
      { name: "name", label: "Nome", kind: "text", required: true, maxLength: 80 },
      { name: "is_default", label: "Depósito padrão", kind: "boolean" },
    ],
    columns: ["code", "name", "is_default"],
  },
  {
    key: "stock-policies", route: "stock-policies", scope: "establishment", permission: "stock",
    title: "Políticas de estoque", singular: "política", feminine: true,
    description: "Como cada produto baixa do estoque e qual o mínimo de reposição.",
    searchPlaceholder: "Buscar política…", sort: "product_id",
    fields: [
      { name: "product_id", label: "Produto", kind: "reference", required: true,
        reference: reference("products") },
      { name: "mode", label: "Comportamento", kind: "choice", required: true, options: stockModes },
      { name: "base_unit_id", label: "Unidade base", kind: "reference", required: true,
        reference: reference("units") },
      { name: "minimum_milli", label: "Estoque mínimo", kind: "quantity" },
      { name: "allow_negative", label: "Permitir saldo negativo", kind: "boolean" },
    ],
    columns: ["product_id", "mode", "minimum_milli", "allow_negative"],
  },
  {
    key: "stock-conversions", route: "stock-conversions", scope: "establishment",
    permission: "stock",
    title: "Conversões", singular: "conversão", feminine: true,
    description: "Fatores de conversão entre a unidade de compra e a unidade base.",
    searchPlaceholder: "Buscar conversão…", sort: "product_id",
    fields: [
      { name: "product_id", label: "Produto", kind: "reference", required: true,
        reference: reference("products") },
      { name: "unit_id", label: "Unidade", kind: "reference", required: true,
        reference: reference("units") },
      { name: "factor_milli", label: "Fator (quantos milésimos da base por unidade)",
        kind: "quantity", required: true },
    ],
    columns: ["product_id", "unit_id", "factor_milli"],
  },
  {
    key: "stock-recipes", route: "stock-recipes", scope: "establishment", permission: "stock",
    title: "Fichas técnicas", singular: "ficha", feminine: true,
    description: "Receitas que explicam o consumo de um produto vendido.",
    searchPlaceholder: "Buscar ficha…", sort: "name",
    fields: [
      { name: "product_id", label: "Produto", kind: "reference", required: true,
        reference: reference("products") },
      { name: "name", label: "Nome", kind: "text", required: true, maxLength: 80 },
      { name: "yield_milli", label: "Rendimento", kind: "quantity" },
      { name: "notes", label: "Observações", kind: "text", maxLength: 255 },
    ],
    columns: ["name", "product_id", "yield_milli"],
  },
  {
    key: "stock-recipe-lines", route: "stock-recipe-lines", scope: "establishment",
    permission: "stock",
    title: "Insumos da ficha", singular: "insumo",
    description: "Componentes consumidos por cada ficha técnica.",
    searchPlaceholder: "Buscar insumo…", sort: "recipe_id",
    fields: [
      { name: "recipe_id", label: "Ficha", kind: "reference", required: true,
        reference: reference("stock-recipes", "establishment") },
      { name: "component_product_id", label: "Produto componente", kind: "reference",
        required: true, reference: reference("products") },
      { name: "quantity_milli", label: "Quantidade", kind: "quantity", required: true },
      { name: "loss_milli", label: "Perda estimada", kind: "quantity" },
    ],
    columns: ["recipe_id", "component_product_id", "quantity_milli", "loss_milli"],
  },
];

export function findResource(key: string): ResourceDef {
  const found = resourceDefs.find(def => def.key === key);
  if (!found) throw new Error(`Recurso desconhecido: ${key}`);
  return found;
}
