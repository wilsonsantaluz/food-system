import AppsIcon from "@mui/icons-material/Apps";
import CakeIcon from "@mui/icons-material/Cake";
import CoffeeIcon from "@mui/icons-material/Coffee";
import GrassIcon from "@mui/icons-material/Grass";
import LocalBarIcon from "@mui/icons-material/LocalBar";
import LocalPizzaIcon from "@mui/icons-material/LocalPizza";
import LunchDiningIcon from "@mui/icons-material/LunchDining";
import RamenDiningIcon from "@mui/icons-material/RamenDining";
import RestaurantIcon from "@mui/icons-material/Restaurant";
import SetMealIcon from "@mui/icons-material/SetMeal";
import TapasIcon from "@mui/icons-material/Tapas";
import type { ReactElement } from "react";

// Ícone da categoria sem cadastro: escolhido pelas palavras do nome (sem acento, sem maiúsculas). Categoria
// desconhecida recebe o talher. Um campo "ícone" no cadastro da categoria pode vir depois.
const rules: [RegExp, ReactElement][] = [
  [/pizz/, <LocalPizzaIcon key="pizza" />],
  [/bebid|suco|refri|cerveja|drink|vinho|agua|chope|caipir/, <LocalBarIcon key="bar" />],
  [/sobremes|doce|bolo|sorvete|pudim|torta/, <CakeIcon key="cake" />],
  [/cafe|padaria|lanche da tarde|cappuccino/, <CoffeeIcon key="coffee" />],
  [/lanche|burger|hamburg|sanduiche|hot ?dog/, <LunchDiningIcon key="lunch" />],
  [/peixe|camar|frutos do mar|marisco|sushi|moqueca/, <SetMealIcon key="meal" />],
  [/massa|macarr|lasanha|espaguete|nhoque|risoto/, <RamenDiningIcon key="ramen" />],
  [/guarnic|acompanh|salada|vegetar|vegan/, <GrassIcon key="grass" />],
  [/porc|petisco|compartilh|entrada|isca|aperitivo|tabua/, <TapasIcon key="tapas" />],
];

export function categoryIcon(name: string | null): ReactElement {
  if (name === null) return <AppsIcon />;
  const text = name.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
  const found = rules.find(([pattern]) => pattern.test(text));
  return found ? found[1] : <RestaurantIcon />;
}
