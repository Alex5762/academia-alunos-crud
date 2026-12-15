# GitHub Codespaces

O Codespace usa o mesmo `compose.yaml` do desenvolvimento local. `.devcontainer/devcontainer.json` seleciona o serviço Apache/PHP 8.2, encaminha a porta 8080 como privada e cria `.env` local a partir do modelo quando necessário.

O processo do servidor PHP/Apache inicia como `www-data` (UID 33), escuta a porta interna 8080 e não precisa de privilégios root. O `remoteUser` do Dev Container permanece `root` para manter acessível a instalação do Codex CLI observada em `/root/.vscode-remote`; essa opção se aplica ao VS Code, terminal, tarefas e depuração, não ao processo principal do serviço Compose. O usuário remoto não foi trocado para UID 1000 porque o Codex está em diretório inacessível a esse UID.

O Git é instalado na imagem pelo `Dockerfile` e fica disponível após rebuild; a imagem configura `/var/www/html` como caminho Git confiável para leitura do workspace montado. O Docker CLI e o socket `/var/run/docker.sock` não fazem parte desta configuração. Portanto, comandos `docker compose`, `docker inspect`, `scripts/docker-install-clean.sh` e `scripts/docker-tests.sh` só podem ser executados em uma máquina/terminal com Docker Engine e Compose v2 acessíveis. Não adicione Docker-in-Docker ou socket externo sem confirmar que o Codespace disponibiliza esse daemon. Para este ambiente, use CI para as suítes isoladas ou execute-as em um host Docker habilitado.

1. Abra o repositório em um Codespace e aguarde o build do container.
2. A inicialização dos serviços é controlada pelo Compose que cria o Codespace. O terminal conectado não tem Docker CLI/socket para consultar `docker compose ps`; confira o painel de Ports/Containers do Codespaces e o estado do serviço pelo healthcheck definido no Compose.
3. Se ainda não houver configuração local, edite `.env` com senhas descartáveis. Não use dados ou credenciais da VM Muse.
4. A instalação limpa exige `docker compose exec` e privilégios administrativos do MariaDB. Execute `bash scripts/docker-install-clean.sh` somente em um host com acesso ao daemon Compose que controla esse serviço e após confirmar que o schema está vazio e o volume é descartável. Não tente aplicar migrations pelo container `web`, que só recebe as credenciais limitadas da aplicação.
5. Abra a porta encaminhada **FitControl** e use `http://localhost:8080` (porta host encaminhada para Apache na porta interna 8080).

O volume nomeado persiste durante a vida do ambiente, sujeito às regras de retenção e remoção do Codespaces. Faça backup antes de recriar o Codespace se precisar preservar dados fictícios. O volume não é backup, e nenhum dump da Muse é importado. A porta 3306 não é encaminhada.

Para encerrar a aplicação mantendo o volume: `docker compose down`. Para apagar o banco descartável do Codespace, use `docker compose down --volumes`.

Os testes destrutivos têm configuração Compose separada, rede interna, banco em `tmpfs` e limpeza automática: `bash scripts/docker-tests.sh <suite>`, executado em host com Docker Engine/Compose v2. Não aponte scripts `tests/prepare-*.sh` diretamente para o banco de desenvolvimento. Playwright nos três browsers continua na CI; não execute a bateria completa de navegadores no Codespace sem avaliar CPU/memória disponíveis.
