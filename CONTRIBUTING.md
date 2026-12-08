# Contribuindo com o Rumo

Obrigado pelo interesse. Antes de abrir um pull request:

1. **Acordo de contribuição (CLA).** Toda contribuição precisa aceitar o [CLA](CLA.md). Basta incluir no PR a frase:
   > Li e aceito o Acordo de Contribuição do Rumo (CLA.md).
2. **Abra uma issue antes** de mudanças grandes, para combinarmos o caminho.
3. **Rode as checagens**: `bin/rails test`, `npm run check`, `bin/rubocop`, `bin/brakeman`.
4. **Textos da interface em português do Brasil**, frases curtas, sem jargão.
5. **Regras de domínio** ficam nos models (`app/models`). Se mudar uma regra que também existe em `app/frontend/lib/rumo.ts`, mude nos dois lugares e cubra com teste.
6. **Histórico é imutável.** Nunca escreva migrações ou código que alterem `activity_logs` existentes.

## Por que um CLA?

A licença do Rumo proíbe uso comercial por terceiros. O CLA garante que o autor possa manter o projeto, mudar a licença no futuro (por exemplo, abrir mais) ou oferecer licenças comerciais, incluindo as contribuições recebidas. Você continua dono do que escreveu.
