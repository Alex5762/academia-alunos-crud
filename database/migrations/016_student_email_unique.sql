-- FitControl — Remediação da homologação do Bloco 03
-- Migração 016: torna o e-mail dos alunos único.
-- A consulta inicial lista colisões segundo a collation da coluna. Se houver
-- colisões, o ALTER TABLE falha; nenhum aluno é apagado, mesclado ou alterado.
-- Resolva os casos manualmente e execute novamente após backup verificável.

USE academia_alunos;

SELECT email AS email_com_colisao, COUNT(*) AS quantidade
FROM alunos
GROUP BY email
HAVING COUNT(*) > 1
ORDER BY quantidade DESC, email;

ALTER TABLE alunos
    ADD CONSTRAINT uq_alunos_email UNIQUE (email);
