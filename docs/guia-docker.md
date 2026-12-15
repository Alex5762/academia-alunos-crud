# Desenvolvimento local com Docker Compose

Este ambiente serve para desenvolvimento e homologação descartável. Não conecte o Compose ao MariaDB da VM Muse, a um banco pessoal, compartilhado ou de produção. O volume nomeado preserva o banco enquanto este ambiente existir; não é backup.

## Requisitos

- Docker Engine e Docker Compose v2.
- Cópia local do repositório.

A imagem usa `php:8.2-apache-bookworm`, imagem oficial PHP com Apache 2.4, compatível com as diretivas `.htaccess` 2.4 já usadas pelo projeto. Instala `pdo_mysql`, Git, o cliente MariaDB e `curl`. Apache/PHP executam como `www-data` e escutam a porta não privilegiada 8080 dentro do container; Compose encaminha a porta host 8080. PDO é a única interface de banco da aplicação. O servidor usa `mod_alias`/`mod_authz_core` já presentes no Apache e permite `.htaccess`, necessário para as regras de bloqueio existentes.

O terminal Codespaces conectado ao serviço `web` não tem Docker CLI/socket nesta configuração. Os comandos abaixo devem ser executados no host que controla o daemon Compose; instalar somente o cliente Docker dentro do container não disponibiliza o daemon.

## Iniciar e parar

```sh
cp .env.example .env
# Edite .env e troque as duas senhas pelos valores locais descartáveis.
docker compose up --build -d
docker compose ps
```

A aplicação fica em `http://localhost:8080` (ou na porta `WEB_PORT`). O serviço web espera o healthcheck do MariaDB. A porta SQL não é publicada no host; só a aplicação conversa com o banco na rede privada do Compose. A aplicação conecta como `fitcontrol_app`, que tem SELECT/INSERT/UPDATE/DELETE no schema e não é a conta root.

Instalação limpa explícita, apenas quando o schema estiver vazio:

```sh
bash scripts/docker-install-clean.sh
```

O script confere os rótulos/imagem/ausência de portas do serviço MariaDB e recusa schemas que já tenham tabelas. Aplica 001–005, 007–013 e 015, insere o marcador antes de 008 e inicializa/verifica a cadeia. **Omite 006** porque uma instalação sem legado não tem dados a revisar; **não executa 016**. Não há administrador automático. O primeiro usuário de desenvolvimento pode ser criado manualmente pelo CLI, dentro deste ambiente descartável, com `docker compose exec web php scripts/provisionar-usuario.php`.

Para parar sem apagar o volume:

```sh
docker compose stop
```

Para remover containers e rede, preservando o volume:

```sh
docker compose down
```

Para apagar também o banco local persistido deste Compose (ação destrutiva):

```sh
docker compose down --volumes
```

Isso não afeta o banco da VM Muse, que não é referenciado pelo ambiente.

## Configuração local

`.env.example` contém somente valores de exemplo. `.env` é ignorado pelo Git e excluído do contexto da imagem. Troque os valores localmente e não reutilize senha real. As credenciais de aplicação são criadas na primeira inicialização do volume por `docker/mariadb/01-create-app-user.sh`. Se mudar usuário/senha depois de criado o volume, recrie o volume descartável ou ajuste a conta pelo procedimento local; as variáveis não recriam contas automaticamente em volume existente.

O usuário SQL da aplicação recebe apenas privilégios de leitura e escrita de dados. Migrations são executadas por script que usa root dentro do container de banco, sem expor a senha root ao container web.

## Segurança do webroot

O projeto ainda serve a raiz do repositório, conforme a restrição desta implementação. Apache habilita `AllowOverride All`; as regras atuais em `.htaccess` continuam responsáveis por bloquear SQL, diretórios internos, configuração e dotfiles. Não retire essas proteções.
