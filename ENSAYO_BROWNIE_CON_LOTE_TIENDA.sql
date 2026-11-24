-- ═══════════════════════════════════════════════════════════════════════════
-- ENSAYO_BROWNIE_CON_LOTE_TIENDA.sql  ·  24-nov-2026  ·  ENSAYO EN SECO · NO ESCRIBE NADA
-- Corre el cuerpo de BROWNIE_CON_LOTE_TIENDA.sql (candado + update) y lo deshace al final.
-- ⚠️ SIN CORRER.
--
-- CÓMO SE LEE
--   Una tabla de 6 filas, todas con ok = true. Si el editor dice «Success. No rows returned»,
--   no llegó al final y no vale. Si sale un error 'brownie_con_lote: …', el candado frenó: es
--   el mismo error que daría el pegado de verdad, y hay que resolver lo que dice antes.
--   La fila 5 cuenta las líneas de Brownie en pedidos de la Tienda ABIERTOS que pasan a pedir
--   lote: el 24-nov es 1 (el #19, por_confirmar_pago). Si dio otro número, no es una falla del
--   ensayo: es que entró o se cerró un pedido. Mirar cuál antes de pegar.
--
-- DESPUÉS DEL ROLLBACK, desde afuera (pg_lector, solo lectura):
--   select id, sin_lote from public.tienda_precio where id = 'brownie';   -- ESPERADO: brownie · t
-- ═══════════════════════════════════════════════════════════════════════════
begin;

create temp table _ensayo_antes as      -- nace dentro de la transacción: el rollback la borra
  select sin_lote from public.tienda_precio where id = 'brownie' and producto_id = 533;

-- ▼▼▼ CUERPO (copia de BROWNIE_CON_LOTE_TIENDA.sql: el candado y el update, sin abrir ni cerrar) ▼▼▼
do $$
begin
  if not exists (select 1 from public.tienda_precio
                  where id = 'brownie' and producto_id = 533 and uom_id = 1 and uom_factor = 1) then
    raise exception 'brownie_con_lote: la fila brownie de tienda_precio no es la medida el 24-nov (533 · uom 1 · factor 1).';
  end if;
  if exists (select 1
               from public.tienda_pedido p
               join public.tienda_pedido_linea l on l.pedido_id = p.id
              where l.producto_id = 'brownie' and p.estado = 'pago_recibido'
                and (p.ent_pedido_id is null or public._tienda_alisto_vigente(p.ent_pedido_id) is null)) then
    raise exception 'brownie_con_lote: hay un pedido de la Tienda con Brownie pagado y sin preparar. Entregarlo antes.';
  end if;
end $$;

update public.tienda_precio
   set sin_lote = false
 where id = 'brownie' and producto_id = 533 and sin_lote;
-- ▲▲▲ FIN DEL CUERPO ▲▲▲

-- Las mismas condiciones con que tienda_preparar / _tienda_entregar / _tienda_exige_salida
-- deciden qué línea lleva lote: (pr.producto_id is not null and not pr.sin_lote).
with r(n, chequeo, valor, esperado) as (values
  (1, 'antes: brownie estaba sin lote',
      (select coalesce(bool_and(sin_lote)::text, 'sin fila') from _ensayo_antes), 'true'),
  (2, 'después: brownie con lote (533)',
      (select count(*)::text from public.tienda_precio
        where id = 'brownie' and producto_id = 533 and not sin_lote), '1'),
  (3, 'después: filas de tienda_precio que siguen sin lote',
      (select count(*)::text from public.tienda_precio where sin_lote), '0'),
  (4, 'pedidos pagados con brownie sin preparar (el candado)',
      (select count(*)::text from public.tienda_pedido p
         join public.tienda_pedido_linea l on l.pedido_id = p.id
        where l.producto_id = 'brownie' and p.estado = 'pago_recibido'
          and (p.ent_pedido_id is null or public._tienda_alisto_vigente(p.ent_pedido_id) is null)), '0'),
  (5, 'líneas de brownie en pedidos abiertos que ahora piden lote',
      (select count(*)::text from public.tienda_pedido p
         join public.tienda_pedido_linea l on l.pedido_id = p.id
         join public.tienda_precio pr on pr.id = l.producto_id
        where l.producto_id = 'brownie' and p.estado in ('por_confirmar_pago', 'pago_recibido')
          and pr.producto_id is not null and not pr.sin_lote), '1'),
  (6, 'el #19: líneas con lote que tienda_preparar le va a pedir',
      (select count(*)::text from public.tienda_pedido p
         join public.tienda_pedido_linea l on l.pedido_id = p.id
         join public.tienda_precio pr on pr.id = l.producto_id
        where p.numero = 19 and pr.producto_id is not null and not pr.sin_lote), '1')
)
select n, chequeo, valor, esperado, valor = esperado as ok from r order by n;
-- ESPERADO: 6 filas, todas ok = true.

rollback;
