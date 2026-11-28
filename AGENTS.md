# Instruções para agentes

## Contexto do repositório

Este repositório centraliza recursos compartilhados de DevOps para projetos pessoais e acadêmicos:

- Workflows reutilizáveis de CI em `.github/workflows/`.
- Skills compartilhadas em `.agents/skills/`.
- Scripts, prompts, templates, testes e documentação de apoio.

Consulte o `README.md` para entender os recursos disponíveis e os guias em `docs/` para detalhes de arquitetura, integração, permissões e configuração.

## Orientações gerais

- Antes de alterar arquivos, consulte `README.md`, `CONTRIBUTING.md` e a documentação da área afetada.
- Trate este repositório como a fonte central de implementações compartilhadas. Projetos consumidores devem manter apenas a configuração necessária para chamar esses recursos.
- Não adicione configurações específicas de um consumidor ao repositório central sem uma necessidade reutilizável e justificada.
- Preserve a separação entre CI determinística e automações opcionais com IA. A CI determinística não pode depender de secrets, provedores de IA ou GitHub App.
- Não introduza abstrações, ferramentas ou etapas adicionais quando uma solução direta já atender ao requisito.
- Não copie implementações ou skills para projetos consumidores quando a versão compartilhada puder ser reutilizada.
- Não conceda tokens do GitHub aos agentes. Operações de publicação e comentários devem seguir o fluxo documentado com GitHub App.
- Não execute testes que chamem modelos reais ou consumam cotas; use mocks, comandos simulados e credenciais fictícias.

## Workflows reutilizáveis

Ao criar ou modificar workflows:

- Mantenha cada implementação centralizada neste repositório e compatível com o uso por `workflow_call`.
- Revise inputs, descrições, valores padrão, outputs, permissões e comportamento quando algum secret estiver ausente.
- Solicite somente as permissões mínimas necessárias e não exponha secrets a etapas que não precisam deles.
- Preserve compatibilidade com os projetos consumidores e atualize os exemplos e a documentação de integração quando houver mudanças de interface.
- Fixe Actions externas por SHA completo e mantenha o comentário de versão correspondente. Consulte `docs/versions.md` antes de atualizar dependências.
- Não adicione nomes de jobs ou configurações aos consumidores quando esse comportamento puder ser definido no workflow central.

## Skills compartilhadas

- Mantenha skills genéricas em `.agents/skills/`.
- Evite referências a caminhos, comandos, tecnologias ou convenções exclusivas de um único projeto consumidor, salvo quando a skill tratar explicitamente dessa integração.
- Ao alterar uma skill, confira se as instruções continuam aplicáveis aos diferentes agentes e repositórios que a utilizam.
- Atualize a documentação de uso quando a estrutura ou o comportamento de uma skill mudar.

## Projetos consumidores

Antes de alterar um recurso compartilhado, considere os projetos que já o utilizam.

- Consulte `docs/adding-a-project.md` para os padrões de integração.
- Prefira corrigir a implementação central em vez de criar contornos ou duplicações nos consumidores.
- Quando uma mudança exigir ajustes nos consumidores, identifique explicitamente os arquivos chamadores e os inputs afetados.
- Não presuma que todos os consumidores usam a mesma stack, estrutura de diretórios ou gerenciador de pacotes.

## Contribuição e validação

Siga `CONTRIBUTING.md` para estratégia de branches, mensagens de commit, pull requests e verificações locais.

Execute as validações aplicáveis à área alterada. Para workflows, use `actionlint` e `zizmor`; para scripts shell, use `shellcheck -x` e os testes Bats pertinentes; para documentação, valide o Markdownlint.

Mantenha as alterações focadas no escopo solicitado e atualize a documentação relacionada quando necessário.
