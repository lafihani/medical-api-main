export const apiConfig = {
  /**
   * Base URL API.
   * En dev: on passe par le proxy Angular (`proxy.conf.json`) pour éviter CORS.
   */
  baseUrl: '/api',
  /**
   * Origine Laravel (sans /api) pour construire des URLs absolues de fichiers.
   * Si ton backend tourne sur un autre port, change cette valeur.
   */
  backendOrigin: 'http://127.0.0.1:8000',
  /** Base URL du serveur Laravel (sans /api) pour les URLs des fichiers (ex. photos pansement). */
  get storageBaseUrl(): string {
    return this.backendOrigin;
  },
  /** Origine du front Angular (liens QR dossier public). */
  get publicAppOrigin(): string {
    if (typeof window !== 'undefined' && window.location?.origin) {
      return window.location.origin;
    }
    return 'http://localhost:4200';
  },
};
