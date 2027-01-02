# Sanctuary Creator (Zoo Tycoon, Roblox)

Simulador de colección de animales de zoológico. El primer animal de cada jugador es un caimán (**Alligator**).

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
- Hay 23 animales en `Animals` de `Config`, cada uno con rareza y hábitat fijos. Caben 9 por hábitat (`MaxPerHabitat`), y hasta 15 con ampliaciones; con el hábitat lleno, los nuevos van al inventario.
- Cada rareza tiene su tiempo entre bayas (`seconds`) y su valor (`value`) en `Rarities`: cuanto más rara, más rápido y más valor. Cada animal los multiplica con `dropTime` y `value` en `Animals`.
- Los modelos están en `ReplicatedStorage.Animals` y son provisionales. Para poner uno de Blockbench, sustituye el `Model` por otro con el mismo nombre, el pivote en el suelo y mirando al frente (-Z). La foto de la tienda sale del propio modelo. No hace falta animarlo: el juego mueve el cuerpo entero al caminar. No cambies los nombres: las partidas guardadas los usan.
- `ServerStorage.World_Backup` es el mapa rectangular anterior. Se puede borrar cuando el nuevo esté aprobado.
- `ServerStorage.IslandTemplate_Backup` es la isla pequeña anterior. También se puede borrar cuando la nueva esté aprobada.

## Explorer Shop
- Muestra todos los animales con foto, precio y existencias. Cambia cada 10 minutos (`ShopSeconds`) a la vez en todos los servidores.
- En `Rarities`: `price` es el precio, `stock` la probabilidad de salir en cada cambio con nivel de zoo 1 y `most` el máximo de unidades por jugador. Siempre hay al menos un animal Common.
- Las tres tiendas tienen un vendedor fijo: el modelo `Vendor` dentro de `EggStore`, `ExplorerShop` y `AnimalMarket` en `Workspace.World.Hub`. Solo existe en la experiencia.

## Hábitats, inventario y venta
- Los animales pasean por su hábitat sin cruzarse. El servidor (`Server/Wander`) decide cada paseo y cada cliente (`Client/Habitats`) mueve los modelos. En el servidor el modelo no se mueve: para saber dónde está un animal, usa `Wander.at`.
- Cada hábitat está cerrado con un portón (`Gate`) que solo se abre cuando se acerca el dueño de la isla.
- El botón "Animals" abre el inventario (`InventorySize`, 50): "Store" guarda un animal y "Place in zoo" lo devuelve a su hábitat. Los guardados no dan bayas ni atraen visitantes.
- En `AnimalMarket` se venden animales por la mitad de su precio (`AnimalRefund`), primero los guardados. El último animal no se puede vender.

## Nivel de zoo
- Cierra el ciclo del juego: los animales dan monedas y puntos, los puntos suben el nivel, el nivel trae más visitantes, sus tickets compran decoración, y la decoración da más puntos. Además, cada nivel aumenta la probabilidad de que la Explorer Shop tenga animales mejores que Common.
- Puntos = suma de `points` de los animales en hábitats (en `Rarities`) y de las decoraciones puestas (en `Decorations`). Los guardados no cuentan, así que el nivel puede bajar.
- `Levels` en `Config` tiene los 10 niveles: puntos necesarios, visitantes a la vez y `luck`, que multiplica `stock`. No cambia las probabilidades del huevo.
- El nivel no se guarda: se calcula con lo que hay en la isla. Se ve arriba en la pantalla (al tocarlo, explica de dónde salen los puntos) y en el cartel del puente, para los demás jugadores.

## Ampliar hábitats
- En el cartel "DECOR / EXPAND" de cada hábitat se amplía con monedas, hasta 3 veces. `Expansions` en `Config` tiene los precios. Cada ampliación da sitio para 2 animales más en ese hábitat (`ExpandAnimals`) y 5 bayas más en la canasta (`ExpandBerries`).
- `Server/Expand` mueve hacia el mar lo que está al fondo, alarga los lados y añade terreno, siempre a partir de la forma de la plantilla. Quita los árboles de detrás. Cada ampliación mide 5 studs (`ExpandDepth`); en total no pueden pasar de 15, porque chocarían con la isla vecina.

## Visitantes y decoración
- Los visitantes llegan en barco, recorren hasta 3 hábitats con animales y pagan tickets en cada uno. El nivel de zoo decide cuántos hay a la vez. `tickets` en `Rarities` es lo que pagan por ver un animal de esa rareza.
- El servidor (`Server/Visitors`) planea cada paseo y cobra; cada cliente (`Client/Visitors`) dibuja a los visitantes a partir de ese plan.
- Los tickets compran decoración en el cartel "DECOR" de cada hábitat propio. Caben 8 por hábitat (`DecorPerHabitat`, igual que los `DecorSpots` de la plantilla). Quitar una devuelve la mitad del precio.
- Los modelos están en `ReplicatedStorage.Decorations`, con las mismas reglas que los animales: mismo nombre, pivote en el suelo y mirando a -Z. Solo existen en la experiencia.

## Guía para jugadores nuevos
- Cinco pasos: recoger bayas, venderlas, comprar un animal, esperar tickets y poner una decoración. Los textos y el premio están en `Guide` y `GuideReward` de `Config`.
- El servidor marca los pasos y los guarda por jugador (`guide`), no por isla. No sale a quien ya tenía una partida. "Skip" la termina sin premio.
- `Client/Guide` dibuja la barra, la línea y la flecha. El camino por el puente y los portones usa las medidas de `IslandTemplate`: si cambian el puente o el sendero, revisen `HUB`, `PLAZA` y `FENCE` en ese script.
- Para volver a verla en Studio, cambien `DataStoreName` por un nombre de pruebas nuevo y después devuélvanlo.

## Motivos para volver
- **Regalos diarios:** siete premios en orden (`Gifts` en `Config`) y luego vuelven a empezar. El séptimo es un animal. Las monedas y la rareza del animal dependen de `gift` y `giftRarity` del nivel de zoo; los tickets se multiplican por el nivel.
- Hay que esperar `GiftHours` (20 horas) entre regalos. Faltar un día no quita nada. Se guardan por jugador (`daily`), no por isla: se cobra uno solo y va a la isla que se está jugando.
- **Ganancias en ausencia:** cada isla guarda cuándo se jugó por última vez (`seen`). Al volver a ella gana lo de ese tiempo, desde `AwayMinutes` y hasta `AwayHours`. El límite por hora es `AwayBaskets` canastas de bayas y `AwayVisits` recorridos por visitante. También cuenta para las otras islas del jugador mientras juega en una.
- La ventana se abre sola al entrar si hay un regalo o ganancias, pero no durante la guía para jugadores nuevos.

## Mejoras con Robux
- Se compran desde el botón "Upgrades". Seis son pases de juego, para siempre: caminar 50% más rápido, el doble de monedas por las bayas, el doble de tickets de los visitantes, recolección automática, 300 bayas a la vez y 150 animales guardados. Los paquetes de monedas son productos que se pueden comprar varias veces. Vender animales y quitar decoración no se duplica, porque entonces comprar y devolver saldría gratis.
- **Falta crearlos** en Creator Hub > Monetization (Passes y Developer Products), donde también se pone el precio, y copiar cada ID en `Passes` y `CoinPacks` de `Config`. Mientras el `id` sea 0, los jugadores no ven la mejora y en Studio su botón la activa para probarla.
- `Server/Passes` pregunta a Roblox quién tiene cada pase; no se guarda en la partida, porque puede terminar (pruebas gratis, reembolsos).
- `Server/CoinPacks` entrega las monedas y solo confirma la compra a Roblox cuando están guardadas. Los últimos 100 recibos se guardan (`receipts`) para no pagar dos veces.
- Como las monedas compran huevos al azar, Roblox exige mostrar la probabilidad de cada animal (botón "Details") y los paquetes se ocultan donde está restringido. Hay que declararlo en el cuestionario de madurez del juego. Si cambian cómo sale el animal del huevo, cambien también esa lista.

## Guardado
- Cada jugador tiene 3 espacios (`SaveSlots` en `Config`) y elige uno al entrar. Puede cambiar con el botón "Island N". Monedas, tickets, animales, inventario, decoración, ampliaciones y bayas recogidas son independientes en cada uno; las existencias de la tienda son comunes a los tres.
- Los tres se guardan juntos en la clave `User_<id>` (versión 7). Las partidas anteriores se convierten solas: los animales de las primeras versiones pasan a ser otros de su misma rareza, y cada "Aggy" pasa a ser un Alligator. Si cambian el nombre de un animal, añadan el anterior a `RenamedAnimals` en `Config` para que nadie lo pierda. Una versión antigua del juego no entiende este formato: no la usen con el mismo `DataStoreName`.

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
- [x] Islas más grandes, visitantes, tickets y decoración, probados en Studio con 3 jugadores simulados. Falta ajustar precios jugando.
- [x] Hábitats cerrados, animales que pasean, inventario y venta de animales, probados en Studio con 3 jugadores simulados
- [x] Nivel de zoo, probado en Studio con un jugador. Ritmo simulado: nivel 5 a los 20 minutos y nivel 10 a las 6 horas. Falta ajustarlo jugando.
- [x] Ampliar hábitats con monedas, probado en Studio con un jugador. En la simulación, la última ampliación llega hacia las 9 horas; después vuelven a sobrar monedas.
- [x] Guía para jugadores nuevos, probada en Studio con un jugador: dura unos 3 minutos
- [x] Regalos diarios y ganancias en ausencia, probados en Studio con un jugador adelantando el reloj. Falta ajustar las cantidades jugando.
- [ ] Mejoras con Robux: programadas y probadas en Studio sin pases reales. Falta crear los pases y productos, y probar una compra.
- [ ] Modelos definitivos de los animales en Blockbench
- [ ] Visuales: 6 niveles de rareza con materiales, accesorios y partículas
- [ ] Arte y sonido: icono 1:1, miniatura 16:9, 5 skins de tienda diaria (Adventurer, Mist, Fire, Ice, Space), sonidos
- [ ] Monetización: passes (2x Cash, Auto-Collect), productos (Coin Packs, Luck Boost), MarketplaceService
- [ ] TikTok 9:16 de 25-30 s que termina en "Search Sanctuary Creator on Roblox"
