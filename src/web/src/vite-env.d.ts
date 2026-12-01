/// <reference types="vite/client" />
/// <reference types="vite-plugin-pwa/react" />

interface ImportMetaEnv {
  readonly VITE_API_BASE_URL?: string;
}

/** Versão do package.json, injetada pelo Vite (exibida na tela de pareamento). */
declare const __APP_VERSION__: string;
