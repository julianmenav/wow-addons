# ChamanMejora

Addon de WoW Forever (Classic+ oficial de Blizzard, cliente Midnight, interfaz 16001) para un chamán mejora. El usuario final es un amigo del autor, que juega en Mac y no es técnico. Todo el texto visible va en español.

## Diseño acordado

- Solo en chamán: icono de Escudo de relámpagos con cargas, icono del encantamiento de arma (Viento Furioso), y aviso grande de Vorágine cuando el Rayo es instantáneo (5 acumulaciones). Rojo parpadeante si falta; sonido para escudo agotado en combate y Vorágine listo.
- Con cualquier clase: marco propio del tanque con su objetivo al lado, y marco del healer con vida y maná grandes. Clic selecciona la unidad. Un solo tanque y un solo healer: rol del juego, o asignación manual.
- Opciones (botón del minimapa o `/chaman`): modo siempre / en mazmorra / nunca, asignar, desbloquear y tamaño, sonidos, diagnóstico.

## Restricciones del cliente

- En combate los datos de auras, vida y poder pueden ser "valores secretos": se pueden pasar a `SetText`, `SetValue`, `string.format`, pero comparar u operar con ellos lanza error. Por eso el código usa `try()` y `issecretvalue`.
- `FocusUnit` está protegido: no hay foco automático. Los marcos son `SecureUnitButtonTemplate` y su atributo `unit` solo se cambia fuera de combate.
- El registro de combate está cerrado a los addons.

## Estado

- Versión 1.0.0 sin probar en el juego: no hay cliente en la máquina de desarrollo. Solo se comprueba la sintaxis con `luac5.1 -p ChamanMejora.lua`.
- Pendiente: recibir la captura del botón Diagnóstico (fuera de combate y en combate) para saber si el escudo y Vorágine se leen en combate, y ajustar.
- Dato sin confirmar: ID del beneficio de Vorágine en Forever (se prueban 408498, 53817, 344179 y la búsqueda por nombre).

## Empaquetar

El addon vive en `ChamanMejora/`: el juego exige que la carpeta se llame igual que el `.toc`. Desde la raíz del repositorio:

```
git archive --prefix=ChamanMejora/ -o ChamanMejora.zip HEAD:marquez-request-addon/ChamanMejora
```

Instalación en Mac: descomprimir en `/Applications/World of Warcraft/_forever_/Interface/AddOns/`.
