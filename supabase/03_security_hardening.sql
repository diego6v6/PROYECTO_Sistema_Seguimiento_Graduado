
-- Migración de refuerzo de seguridad para el esquema existente de Supabase.
-- Revisar y ejecutar primero en un proyecto que no sea de producción.
-- No se elimina ningún registro.

-- Solo se permiten los roles admitidos; los registros antiguos
-- con el rol ADMINISTRADOR se conservan, pero ya no reciben
-- privilegios dentro de la aplicación.
create or replace function public.obtener_rol_usuario()
returns text language sql security definer stable set search_path = ''
as $$
  select case when r.nombre in ('SUPER_ADMIN', 'GRADUADO') then r.nombre else null end
  from public.perfiles p join public.roles r on r.id = p.id_rol
  where p.id = auth.uid() limit 1;
$$;
revoke all on function public.obtener_rol_usuario() from public, anon;
grant execute on function public.obtener_rol_usuario() to authenticated;

-- Los usuarios autenticados no pueden modificar id_rol mediante
-- PostgREST o SQL directo.
-- Los cambios de rol se delegan a una función RPC SECURITY DEFINER
-- exclusiva para SUPER_ADMIN.
revoke update on table public.perfiles from public, anon, authenticated;
grant update (nombres, apellidos, telefono) on table public.perfiles to authenticated;

create or replace function public.administrar_rol_usuario(p_usuario_id uuid, p_rol_id bigint)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  v_actor_role text;
  v_target_role text;
  v_superadmin_count bigint;
begin
  if auth.uid() is null then
    raise exception 'Se requiere autenticación.' using errcode = '42501';
  end if;
  select r.nombre into v_actor_role from public.perfiles p
    join public.roles r on r.id = p.id_rol where p.id = auth.uid();
  if v_actor_role is distinct from 'SUPER_ADMIN' then
    raise exception 'Solo SUPER_ADMIN puede gestionar los roles.' using errcode = '42501';
  end if;
  if p_usuario_id = auth.uid() then
    raise exception 'No puedes cambiar tu propio rol.' using errcode = '42501';
  end if;
  select nombre into v_target_role from public.roles where id = p_rol_id;
  if v_target_role is null or v_target_role not in ('SUPER_ADMIN', 'GRADUADO') then
    raise exception 'El rol seleccionado no es válido.' using errcode = '22023';
  end if;
  perform 1 from public.perfiles where id = p_usuario_id for update;
  if not found then raise exception 'El usuario no existe.' using errcode = 'P0002'; end if;
  if exists (select 1 from public.perfiles p join public.roles r on r.id = p.id_rol
             where p.id = p_usuario_id and r.nombre = 'SUPER_ADMIN')
     and v_target_role <> 'SUPER_ADMIN' then
    select count(*) into v_superadmin_count from public.perfiles p
      join public.roles r on r.id = p.id_rol where r.nombre = 'SUPER_ADMIN';
    if v_superadmin_count <= 1 then
      raise exception 'Debe existir al menos un SUPER_ADMIN.' using errcode = '23514';
    end if;
  end if;
  update public.perfiles set id_rol = p_rol_id where id = p_usuario_id;
end;
$$;
revoke all on function public.administrar_rol_usuario(uuid, bigint) from public, anon;
grant execute on function public.administrar_rol_usuario(uuid, bigint) to authenticated;

-- Las funciones de los disparadores hacen referencia a objetos de la
-- aplicación mediante nombres de esquema explícitos.
-- Se elimina el riesgo de resolución de nombres y los permisos
-- de ejecución directa de estas funciones.
alter function public.crear_perfil_usuario() set search_path = '';
alter function public.registrar_auditoria() set search_path = '';
alter function public.validar_respuesta_pregunta() set search_path = '';
alter function public.validar_respuesta_opcion() set search_path = '';
alter function public.validar_encuesta_completada() set search_path = '';
revoke all on function public.crear_perfil_usuario() from public, anon, authenticated;
revoke all on function public.registrar_auditoria() from public, anon, authenticated;
revoke all on function public.validar_respuesta_pregunta() from public, anon, authenticated;
revoke all on function public.validar_respuesta_opcion() from public, anon, authenticated;
revoke all on function public.validar_encuesta_completada() from public, anon, authenticated;

-- Los registros de auditoría son de solo inserción para los clientes
-- de la aplicación.
-- La función del disparador los inserta utilizando los permisos de su
-- propietario; RLS restringe las consultas administrativas.
revoke all on table public.auditoria from public, anon, authenticated;
grant select on table public.auditoria to authenticated;

-- Mantener RLS habilitado y denegar permisos de tablas a usuarios anónimos.
alter table public.roles enable row level security;
alter table public.perfiles enable row level security;
alter table public.graduados enable row level security;
alter table public.encuestas enable row level security;
alter table public.preguntas enable row level security;
alter table public.opciones_pregunta enable row level security;
alter table public.respuestas_encuesta enable row level security;
alter table public.respuestas enable row level security;
alter table public.respuestas_opciones enable row level security;
alter table public.recomendaciones enable row level security;
alter table public.auditoria enable row level security;

revoke all on table public.roles, public.perfiles, public.graduados,
  public.encuestas, public.preguntas, public.opciones_pregunta,
  public.respuestas_encuesta, public.respuestas, public.respuestas_opciones,
  public.recomendaciones, public.auditoria from anon;

revoke update (id_rol) on table public.perfiles from public, anon, authenticated;

-- Restringir las columnas modificables cuyos valores son controlados
-- por la base de datos o por un administrador.
-- Las políticas RLS siguen aplicándose a todas las operaciones autorizadas.
revoke insert, update on table public.recomendaciones from public, anon, authenticated;
grant insert (id_graduado, mensaje) on table public.recomendaciones to authenticated;
grant update (mensaje, estado, respuesta_admin, id_usuario_revisor, fecha_revision)
  on table public.recomendaciones to authenticated;

revoke insert, update on table public.respuestas_encuesta from public, anon, authenticated;
grant insert (id_encuesta, id_graduado) on table public.respuestas_encuesta to authenticated;
grant update (estado) on table public.respuestas_encuesta to authenticated;

revoke insert, update on table public.respuestas from public, anon, authenticated;
grant insert (id_respuesta_encuesta, id_pregunta, respuesta_texto, id_opcion)
  on table public.respuestas to authenticated;
grant update (respuesta_texto, id_opcion) on table public.respuestas to authenticated;

revoke insert, update, delete on table public.respuestas_opciones from public, anon, authenticated;
grant insert (id_respuesta, id_opcion) on table public.respuestas_opciones to authenticated;
grant delete on table public.respuestas_opciones to authenticated;
