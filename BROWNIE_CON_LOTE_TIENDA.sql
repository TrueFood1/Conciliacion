-- ════════════════════════════════════════════════════════════════════════
-- BROWNIE_CON_LOTE_TIENDA.sql — la Tienda pasa a pedir lote para el Brownie [533]
-- ⚠️ SIN APLICAR (24-nov-2026). Se pega EL MISMO DÍA en que se publica
--    `ENT_BROWNIE_LOTE_DESDE` en index.html, y no antes ni después.
--
-- POR QUÉ ES UN PEGADO Y NO SOLO LA CONSTANTE. En la Tienda el «sin lote» NO lo decide la
-- pantalla: lo decide la base con `tienda_precio.sin_lote` (medido el 24-nov con pg_lector:
-- tienda_preparar, _tienda_entregar, _tienda_exige_salida y _tienda_marcar_sin_lote leen esa
-- columna, y la fila 'brownie' está en true). Si cambia uno y el otro no, un pedido de la
-- Tienda con Brownie falla al preparar:
--   · pantalla encendida + base en true  → la pantalla manda lotes del Brownie y la base
--     cuenta una línea menos → 'tienda:parcial' (o 'tienda:sin_lotes' si es solo Brownie);
--   · pantalla apagada + base en false   → la pantalla no manda lote y la base lo exige
--     → 'tienda:parcial'.
--
-- EL CANDADO DE ADENTRO: si hay un pedido de la Tienda con Brownie pagado y sin preparar,
-- NO se cambia nada (raise → rollback). Ese pedido se prepara primero, con la regla vieja.
-- Al 24-nov hay uno solo con Brownie abierto: el #19, en `por_confirmar_pago`.
-- ════════════════════════════════════════════════════════════════════════
begin;

do $$
begin
  if exists (select 1
               from public.tienda_pedido p
               join public.tienda_pedido_linea l on l.pedido_id = p.id
              where l.producto_id = 'brownie' and p.estado = 'pago_recibido'
                and (p.ent_pedido_id is null or public._tienda_alisto_vigente(p.ent_pedido_id) is null)) then
    raise exception 'brownie_con_lote: hay un pedido de la Tienda con Brownie pagado y sin preparar. Prepararlo antes.';
  end if;
end $$;

update public.tienda_precio
   set sin_lote = false
 where id = 'brownie' and producto_id = 533 and sin_lote;

-- LA PRUEBA DE QUE ENTRÓ, adentro de la transacción y justo antes del commit.
select (select count(*) from public.tienda_precio
         where id = 'brownie' and producto_id = 533 and not sin_lote) as brownie_con_lote,
       (select count(*) from public.tienda_precio where sin_lote)      as quedan_sin_lote;
-- ESPERADO: 1 · 0
-- Si el editor dice «Success. No rows returned», NO llegó hasta acá: no se aplicó.

commit;

-- VOLVER ATRÁS (solo si se apaga ENT_BROWNIE_LOTE_DESDE):
--   update public.tienda_precio set sin_lote = true where id = 'brownie' and producto_id = 533;
