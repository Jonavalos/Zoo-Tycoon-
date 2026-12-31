# Sanctuary Creator (Zoo Tycoon, Roblox)

Simulador de colección protagonizado por **Aggy**, un caimán bebé (diseño turquesa tipo juguete de vinilo).

## Qué hay en este repositorio
`src/` contiene los tres scripts del juego. **El mapa (`Workspace.World`) no está aquí:** vive en el lugar de Roblox. Guárdalo como `.rbxl` (File > Save to File) y súbelo a este repositorio.

Los scripts no se sincronizan solos con Roblox. Además de ellos, el juego necesita:
- el mapa `Workspace.World`
- un `RemoteEvent` llamado `Notify` en `ReplicatedStorage.Shared`

## Configuración de la experiencia
- Game Settings > Security > Enable Studio Access to API Services
- Máximo de jugadores por servidor: 6

## Estado
- [x] Mascota elegida (opción 4)
- [x] Fase 1: isla rectangular, 6 hábitats, spawn, Egg Store, círculo de venta, Explorer Shop
- [ ] Fase 2 (escrita, probada en parte): funcionan la asignación de hábitat, las bayas y su recolección. Falta probar venta, compras, huevos y guardado.
- [ ] Fase 3: seis rarezas (Common a Ultra Special), fusión de 3 iguales, Combine para multiplicador permanente
- [ ] Visuales: Aggy en GLB con colores horneados, 6 niveles de rareza con materiales, accesorios y partículas
- [ ] Arte y sonido: icono 1:1, miniatura 16:9, 5 skins de tienda diaria (Adventurer, Mist, Fire, Ice, Space), sonidos
- [ ] Monetización: passes (2x Cash, Auto-Collect), productos (Coin Packs, Luck Boost, Skip Rebirth), MarketplaceService
- [ ] TikTok 9:16 de 25-30 s que termina en "Search Sanctuary Creator on Roblox"
