# Contribuindo com o Rumo

Obrigado pelo interesse! O Rumo é open source sob a [Apache License 2.0](LICENSE).

## Antes do pull request

1. **Abra uma issue** para mudanças grandes, para combinarmos o caminho.
2. **Rode as checagens**: `bin/rails test`, `bin/rails test:system`, `npm run check`, `bin/rubocop`, `bin/brakeman`.
3. **Textos da interface** ficam nos arquivos de tradução (`config/locales` e `app/frontend/locales`), em português do Brasil primeiro, com frases curtas e sem jargão.
4. **Regras de domínio** ficam nos models (`app/models`). Se mudar uma regra que também existe em `app/frontend/lib/rumo.ts`, mude nos dois lugares e cubra com teste.
5. **O histórico é imutável.** Nunca escreva migrações ou código que alterem `activity_logs` existentes.

## Certificado de Origem (DCO)

Não pedimos CLA. Em vez disso, cada commit precisa de uma linha `Signed-off-by`, que declara que você tem o direito de enviar a contribuição sob a licença do projeto ([developercertificate.org](https://developercertificate.org)):

```bash
git commit -s -m "Sua mensagem"
```

Ao contribuir, você concorda que sua contribuição é licenciada sob a Apache License 2.0, como diz a seção 5 da licença.
