BEGIN;

REVOKE ALL PRIVILEGES ON TABLE
    public.usuarios,
    public.livros,
    public.autores,
    public.categorias,
    public.livro_autor,
    public.livro_categoria,
    public.acervo
FROM PUBLIC, anon, authenticated;

GRANT SELECT ON TABLE
    public.livros,
    public.autores,
    public.categorias,
    public.livro_autor,
    public.livro_categoria
TO authenticated;

GRANT SELECT ON public.usuarios
TO authenticated;

GRANT UPDATE (nome) ON public.usuarios
TO authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE
ON public.acervo
TO authenticated;

CREATE OR REPLACE FUNCTION
    public.criar_perfil_usuario()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    INSERT INTO public.usuarios (id, nome)
    VALUES (
        NEW.id,
        NEW.raw_user_meta_data ->> 'nome'
    )
    ON CONFLICT (id) DO NOTHING;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION
    public.criar_perfil_usuario()
FROM PUBLIC, anon, authenticated;

GRANT USAGE ON SCHEMA public
TO authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE
ON public.acervo
TO authenticated;

CREATE TRIGGER trg_criar_perfil_usuario
AFTER INSERT ON auth.users
FOR EACH ROW
EXECUTE FUNCTION
    public.criar_perfil_usuario();

INSERT INTO public.usuarios (id, nome)
SELECT
    id,
    raw_user_meta_data ->> 'nome'
FROM auth.users
ON CONFLICT (id) DO NOTHING;

CREATE POLICY usuarios_select_proprio
ON public.usuarios
FOR SELECT
TO authenticated
USING (
    (SELECT auth.uid()) = id
);

CREATE POLICY usuarios_update_proprio
ON public.usuarios
FOR UPDATE
TO authenticated
USING (
    (SELECT auth.uid()) = id
)
WITH CHECK (
    (SELECT auth.uid()) = id
);

CREATE POLICY livros_select
ON public.livros
FOR SELECT
TO authenticated
USING (TRUE);

CREATE POLICY autores_select
ON public.autores
FOR SELECT
TO authenticated
USING (TRUE);

CREATE POLICY categorias_select
ON public.categorias
FOR SELECT
TO authenticated
USING (TRUE);

CREATE POLICY livro_autor_select
ON public.livro_autor
FOR SELECT
TO authenticated
USING (TRUE);

CREATE POLICY livro_categoria_select
ON public.livro_categoria
FOR SELECT
TO authenticated
USING (TRUE);

CREATE POLICY acervo_select_proprio
ON public.acervo
FOR SELECT
TO authenticated
USING (
    (SELECT auth.uid()) = usuario_id
);

CREATE POLICY acervo_insert_proprio
ON public.acervo
FOR INSERT
TO authenticated
WITH CHECK (
    (SELECT auth.uid()) = usuario_id
);

CREATE POLICY acervo_update_proprio
ON public.acervo
FOR UPDATE
TO authenticated
USING (
    (SELECT auth.uid()) = usuario_id
)
WITH CHECK (
    (SELECT auth.uid()) = usuario_id
);

CREATE POLICY acervo_delete_proprio
ON public.acervo
FOR DELETE
TO authenticated
USING (
    (SELECT auth.uid()) = usuario_id
);

COMMIT;

SELECT
    tablename,
    policyname,
    roles,
    cmd,
    qual,
    with_check
FROM pg_policies
WHERE schemaname = 'public'
ORDER BY tablename, policyname;

SELECT
    trigger_name,
    event_object_schema,
    event_object_table,
    action_timing,
    event_manipulation
FROM information_schema.triggers
WHERE trigger_name = 'trg_criar_perfil_usuario';

SELECT
    id,
    nome,
    criado_em
FROM public.usuarios
ORDER BY criado_em;

SELECT
    u.id,
    p.nome,
    CASE
        WHEN p.id IS NOT NULL THEN 'OK'
        ELSE 'Perfil ausente'
    END AS situacao
FROM auth.users u
LEFT JOIN public.usuarios p
    ON p.id = u.id;

SELECT
    u.id,
    p.nome,
    CASE
        WHEN p.id IS NOT NULL THEN 'OK'
        ELSE 'Perfil ausente'
    END AS situacao
FROM auth.users u
LEFT JOIN public.usuarios p
    ON p.id = u.id;

SELECT
    has_table_privilege(
        'anon', 'public.acervo', 'SELECT'
    ) AS anon_leitura,

    has_table_privilege(
        'authenticated', 'public.acervo', 'SELECT'
    ) AS autenticado_leitura,

    has_table_privilege(
        'authenticated', 'public.acervo', 'INSERT'
    ) AS autenticado_cadastro,

    has_table_privilege(
        'authenticated', 'public.livros', 'INSERT'
    ) AS cadastro_catalogo;

SELECT id, criado_em
FROM public.usuarios
ORDER BY criado_em;

BEGIN;

DO $$
DECLARE
    usuario_a UUID := 'UUID_DO_USUARIO_A';
    usuario_b UUID := 'UUID_DO_USUARIO_B';
    livro_teste BIGINT;
BEGIN
    INSERT INTO public.livros (titulo)
    VALUES ('Teste temporário de RLS')
    RETURNING id INTO livro_teste;

    INSERT INTO public.acervo
        (usuario_id, livro_id)
    VALUES
        (usuario_a, livro_teste),
        (usuario_b, livro_teste);
END;
$$;

SET LOCAL ROLE authenticated;

SELECT set_config(
    'request.jwt.claim.sub',
    'UUID_DO_USUARIO_A',
    TRUE
);

SELECT
    a.usuario_id,
    l.titulo
FROM public.acervo a
JOIN public.livros l
    ON l.id = a.livro_id
WHERE l.titulo = 'Teste temporário de RLS';

ROLLBACK;