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

## Configuración de la experiencia
- Game Settings > Security > Enable Studio Access to API Services
- Máximo de jugadores por servidor: 6

## Estado
- [x] Mascota elegida (opción 4)
- [x] Fase 1: isla rectangular, 6 hábitats, spawn, Egg Store, círculo de venta, Explorer Shop
- [x] Fase 2: hábitat, bayas, venta, compras, huevos y guardado, probados en Studio con un jugador. Falta probar con varios jugadores.
- [x] Fase 3: seis rarezas (Common a Ultra Special), fusión de 3 iguales, Combine para multiplicador permanente, probados en Studio con un jugador. Falta probar con varios jugadores y ajustar el ritmo jugando.
- [ ] Visuales: Aggy en GLB con colores horneados, 6 niveles de rareza con materiales, accesorios y partículas
- [ ] Arte y sonido: icono 1:1, miniatura 16:9, 5 skins de tienda diaria (Adventurer, Mist, Fire, Ice, Space), sonidos
- [ ] Monetización: passes (2x Cash, Auto-Collect), productos (Coin Packs, Luck Boost, Skip Rebirth), MarketplaceService
- [ ] TikTok 9:16 de 25-30 s que termina en "Search Sanctuary Creator on Roblox"
