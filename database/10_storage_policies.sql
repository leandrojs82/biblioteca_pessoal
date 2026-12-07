-- Biblioteca Pessoal | Etapa 3.7.3
-- Instalacao inicial: executar apenas em ambiente sem estas politicas.
-- No ambiente atual, as quatro politicas ja existem.
-- Execute somente as consultas de auditoria abaixo, se necessario.

BEGIN;

CREATE POLICY capas_select_proprio
ON storage.objects
FOR SELECT
TO authenticated
USING (
    bucket_id = 'capas'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::TEXT
);

CREATE POLICY capas_insert_proprio
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
    bucket_id = 'capas'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::TEXT
);

CREATE POLICY capas_update_proprio
ON storage.objects
FOR UPDATE
TO authenticated
USING (
    bucket_id = 'capas'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::TEXT
)
WITH CHECK (
    bucket_id = 'capas'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::TEXT
);

CREATE POLICY capas_delete_proprio
ON storage.objects
FOR DELETE
TO authenticated
USING (
    bucket_id = 'capas'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::TEXT
);

COMMIT;

-- AUDITORIA: consultas somente de leitura.
SELECT policyname, permissive, roles, cmd, qual, with_check
FROM pg_policies
WHERE schemaname = 'storage' AND tablename = 'objects'
ORDER BY policyname;

-- Auditoria da etapa 3.7.3, antes do upload das capas.
WITH politicas AS (
    SELECT * FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects'
), testes AS (
    SELECT 'Bucket privado' AS teste, 1 AS esperado, COUNT(*) AS encontrado
    FROM storage.buckets WHERE id = 'capas' AND public = FALSE
    UNION ALL
    SELECT 'RLS habilitado', 1, COUNT(*)
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'storage' AND c.relname = 'objects' AND c.relrowsecurity
    UNION ALL
    SELECT 'Politica SELECT', 1, COUNT(*) FROM politicas
    WHERE policyname = 'capas_select_proprio' AND cmd = 'SELECT'
      AND qual IS NOT NULL AND with_check IS NULL
    UNION ALL
    SELECT 'Politica INSERT', 1, COUNT(*) FROM politicas
    WHERE policyname = 'capas_insert_proprio' AND cmd = 'INSERT'
      AND qual IS NULL AND with_check IS NOT NULL
    UNION ALL
    SELECT 'Politica UPDATE', 1, COUNT(*) FROM politicas
    WHERE policyname = 'capas_update_proprio' AND cmd = 'UPDATE'
      AND qual IS NOT NULL AND with_check IS NOT NULL
    UNION ALL
    SELECT 'Politica DELETE', 1, COUNT(*) FROM politicas
    WHERE policyname = 'capas_delete_proprio' AND cmd = 'DELETE'
      AND qual IS NOT NULL AND with_check IS NULL
    UNION ALL
    SELECT 'Total de politicas', 4, COUNT(*) FROM politicas
    UNION ALL
    SELECT 'Politicas para authenticated', 4, COUNT(*) FROM politicas
    WHERE roles = ARRAY['authenticated']::NAME[]
    UNION ALL
    SELECT 'Bucket sem objetos', 0, COUNT(*) FROM storage.objects WHERE bucket_id = 'capas'
    UNION ALL
    SELECT 'Acervo preservado', 150, COUNT(*) FROM public.acervo
    UNION ALL
    SELECT 'Capas externas preservadas', 148, COUNT(*) FROM public.acervo WHERE capa_url IS NOT NULL
    UNION ALL
    SELECT 'Capas Base64 preservadas', 2, COUNT(*) FROM staging.vw_livros_tratados WHERE capa_base64 IS NOT NULL
)
SELECT teste, esperado, encontrado,
    CASE WHEN esperado = encontrado THEN 'APROVADO' ELSE 'REPROVADO' END AS resultado,
    COUNT(*) OVER () AS total_testes,
    COUNT(*) FILTER (WHERE esperado = encontrado) OVER () AS total_aprovados
FROM testes ORDER BY teste;
