# Sanctuary Creator (Zoo Tycoon, Roblox)

Simulador de colección protagonizado por **Aggy**, un caimán bebé (diseño turquesa tipo juguete de vinilo).

## Dónde está cada cosa
- **Experiencia de Roblox "Zoo Tycoon V0"** (lugar 111285663867002): el juego que editamos juntos con Team Create. Aquí viven el mapa, los modelos y la iluminación.
- **Rama `berries-y-huevos`**: aquí trabajamos los dos. `src/` tiene los scripts.
- `SanctuaryCreator.rbxl`: el lugar original, como respaldo. No se actualiza solo.
- El zoo anterior está en la rama `claude/project-thread-qyoky0` y en la versión 10 del historial de la experiencia.

## Cómo se sincroniza
| Qué | Cómo |
| --- | --- |
| Mapa, modelos e iluminación | Team Create los comparte entre los dos. No van a GitHub. |
| Scripts, entre Studio y la carpeta `src/` | Script Sync, en los dos sentidos, cuando está activado. |
| Scripts, entre `src/` y GitHub | A mano: commit y push para subir, pull para bajar. |

Script Sync viene incluido en Studio. Se activa una vez por PC, con clic derecho en la carpeta dentro del Explorador, **Script Sync > Sync with Directory...**:

| Carpeta en Studio | Carpeta en el repositorio |
| --- | --- |
| `ReplicatedStorage/Shared` | `src/ReplicatedStorage/Shared` |
| `ServerScriptService/Server` | `src/ServerScriptService/Server` |
| `StarterPlayer/StarterPlayerScripts/Client` | `src/StarterPlayer/StarterPlayerScripts/Client` |

Si Studio pregunta qué versión conservar, revisa la lista de cambios antes de elegir.

Reglas:
1. No editen los dos el mismo script a la vez: uno puede borrar los cambios del otro.
2. Lo más seguro es que solo uno tenga Script Sync activado en cada carpeta.
3. No cambien de rama con Script Sync activado: los scripts de la otra rama entrarían en la experiencia.
4. `Notify` (RemoteEvent, dentro de `Shared`) no es un script, así que solo existe en la experiencia.

## Mapa de islas
- La isla central (`Workspace.World`) tiene el spawn, las tiendas y la zona de venta.
- Cada jugador recibe una isla con 6 hábitats y un puente. El servidor la copia de `ServerStorage.IslandTemplate` al entrar y la quita al salir. Para cambiar todas las islas, edita esa plantilla, sin mover su pivote (el centro del mapa).
- Hay 23 animales en `Animals` de `Config`, cada uno con rareza y hábitat fijos. Caben 6 por hábitat; con el hábitat lleno, uno mejor sustituye al que menos gana.
- Cada rareza tiene su tiempo entre bayas (`seconds`) y su valor (`value`) en `Rarities`: cuanto más rara, más rápido y más valor. Cada animal los multiplica con `dropTime` y `value` en `Animals`.
- Los modelos están en `ReplicatedStorage.Animals` y son provisionales. Para poner uno de Blockbench, sustituye el `Model` por otro con el mismo nombre, el pivote en el suelo y mirando al frente (-Z). La foto de la tienda sale del propio modelo. No cambies los nombres: las partidas guardadas los usan.
- `ServerStorage.World_Backup` es el mapa rectangular anterior. Se puede borrar cuando el nuevo esté aprobado.

## Explorer Shop
- Muestra todos los animales con foto, precio y existencias. Cambia cada 10 minutos (`ShopSeconds`) a la vez en todos los servidores.
- En `Rarities`: `price` es el precio, `stock` la probabilidad de salir en cada cambio y `most` el máximo de unidades por jugador. Siempre hay al menos un animal Common.
- Las dos tiendas tienen un vendedor fijo: el modelo `Vendor` dentro de `EggStore` y `ExplorerShop` en `Workspace.World.Hub`. Solo existe en la experiencia.

## Guardado
- Cada jugador tiene 3 espacios (`SaveSlots` en `Config`) y elige uno al entrar. Puede cambiar con el botón "Island N". Monedas, animales y bayas recogidas son independientes en cada uno; las existencias de la tienda son comunes a los tres.
- Los tres se guardan juntos en la clave `User_<id>` (versión 4). Las partidas anteriores se convierten solas: cada Aggy pasa a ser un animal de su misma rareza. Una versión antigua del juego no entiende este formato: no la usen con el mismo `DataStoreName`.

## Configuración de la experiencia
- Game Settings > Security > Enable Studio Access to API Services
- Máximo de jugadores por servidor: 6, igual que las posiciones de `IslandAngles` en `Config`

## Estado
- [x] Mascota elegida (opción 4)
- [x] Fase 1: isla rectangular, 6 hábitats, spawn, Egg Store, círculo de venta, Explorer Shop
- [x] Fase 2: hábitat, bayas, venta, compras, huevos y guardado, probados en Studio con un jugador. Falta probar con varios jugadores.
- [x] Fase 3: seis rarezas. La fusión y el Combine se quitaron; ahora se progresa con la tienda.
- [x] Mapa de islas: isla central y una isla por jugador, probado en Studio con 3 jugadores simulados
- [x] Tres islas guardadas por jugador, con menú de selección, probado en Studio con 3 jugadores simulados
- [x] 22 animales nuevos y Explorer Shop rotativa, probados en Studio con 3 jugadores simulados. Falta ajustar el ritmo jugando.
- [ ] Modelos definitivos de los animales en Blockbench
- [ ] Visuales: Aggy en GLB con colores horneados, 6 niveles de rareza con materiales, accesorios y partículas
- [ ] Arte y sonido: icono 1:1, miniatura 16:9, 5 skins de tienda diaria (Adventurer, Mist, Fire, Ice, Space), sonidos
- [ ] Monetización: passes (2x Cash, Auto-Collect), productos (Coin Packs, Luck Boost), MarketplaceService
- [ ] TikTok 9:16 de 25-30 s que termina en "Search Sanctuary Creator on Roblox"
