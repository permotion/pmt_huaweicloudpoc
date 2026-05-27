# Module: iam

Modulo reutilizable para perfiles de acceso en Huawei Cloud.

## Responsabilidad

- Definir perfiles `admin`, `developer`, `readonly`.
- Crear grupos IAM por perfil.
- Crear politicas custom base por perfil.
- Crear asignaciones de politicas a nivel de proyecto.
- Crear usuarios IAM opcionalmente (`create_users = true`) a partir de `group_members`.
- Soportar membresia de grupos por `user_id` (si se proporcionan IDs).
- Exponer IDs y datos para auditoria.

## Politicas en templates

Las policies IAM se definen en `tpl/*.json.tftpl`:

- `tpl/admin.json.tftpl`
- `tpl/developer_dev.json.tftpl`
- `tpl/developer_prod.json.tftpl`
- `tpl/readonly.json.tftpl`
