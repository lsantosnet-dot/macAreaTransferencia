# QuickClip

Histórico da área de transferência para macOS 14+, na barra de menus. Uso pessoal.

## Instalar

Requer Xcode 16 ou mais novo.

```bash
scripts/install.sh
```

O script compila, copia para `/Applications`, ativa a extensão do Finder, abre o app e reinicia o Finder.

### Assinatura (recomendado)

Sem um time, o app é assinado só localmente e o macOS pode esquecer a permissão de Acessibilidade a cada recompilação.
Para evitar isso, adicione seu Apple ID (a conta gratuita serve) em Xcode › Settings › Accounts e informe o Team ID:

```bash
TEAM_ID=XXXXXXXXXX scripts/install.sh
```

Pelo Xcode: abra `QuickClip.xcodeproj` e, em **Signing & Capabilities**, escolha o mesmo *Team* nos dois targets.

## Capturar tela

Clique no ícone do QuickClip e no botão de câmera (ou botão direito no ícone › **Capturar tela**).
Arraste para marcar a área, anote e clique em **Copiar**. A captura também entra no histórico.
Funciona na tela onde está o mouse.

| Tecla | Ação |
|---|---|
| ⏎ ou ⌘C | Copiar |
| ⌘Z | Desfazer |
| ⌘S | Salvar em arquivo |
| esc | Cancelar |

Requer a permissão de **Gravação de Tela**. Se ela parar de funcionar após recompilar:

```bash
tccutil reset ScreenCapture com.lsantosnet.QuickClip
```

## Checklist de permissões

- [ ] **Extensões do Finder**: Ajustes do Sistema › Geral › Itens de Início e Extensões › Extensões (Finder) › ativar **QuickClip**.
      Em algumas versões do macOS fica em Privacidade e Segurança › Extensões. O botão *Ativar…* nos Ajustes do app abre a tela certa.
- [ ] **Colar automaticamente**: Ajustes do Sistema › Privacidade e Segurança › ativar **QuickClip** em **Acessibilidade**.
      Em versões recentes do macOS a seção tem outro nome (controle do dispositivo ou proteção do sistema e dos apps), e a tela de Acessibilidade não lista o app.
- [ ] **Área de transferência**: se o macOS perguntar se o QuickClip pode colar de outros apps, permita sempre.

Se a Acessibilidade aparecer ativada mas o app não colar, remova a entrada e conceda de novo:

```bash
tccutil reset Accessibility com.lsantosnet.QuickClip
```

```bash
tccutil reset PostEvent com.lsantosnet.QuickClip
```

## Testar

Testes da lógica:

```bash
swift test
```

Abrir o painel pelo URL Scheme:

```bash
open quickclip://open
```

Ver se a extensão está ativa (um `+` no início da linha):

```bash
pluginkit -m -i com.lsantosnet.QuickClip.FinderSync
```

Gerar um item no histórico:

```bash
echo "teste QuickClip" | pbcopy
```

Roteiro manual:

1. Copie um texto formatado, um link, uma imagem e um arquivo: os quatro aparecem na lista.
2. No TextEdit, aperte ⌃⌘V e Enter: o item é colado. ⇧Enter cola sem formatação.
3. Clique com o botão direito na Área de Trabalho e escolha **QuickClip - Histórico**.
4. Pause a captura, copie algo e retome: o item não entra.

## Atalhos no painel

| Tecla | Ação |
|---|---|
| ↑ ↓ | Navegar |
| ⏎ | Colar |
| ⇧⏎ | Colar como texto puro |
| ⌥⏎ | Só copiar |
| ⇥ ⇧⇥ | Trocar o filtro por tipo |
| ⌘E | Editar texto ou link |
| ⌘⏎ / esc | Salvar / cancelar a edição |
| ⌘P | Fixar / desafixar |
| ⌘⌫ | Apagar |
| ⌘Y | Pré-visualização |
| ⌘, | Ajustes |
| esc | Fechar |

Também dá para arrastar um item da lista para outro app. Com vários arquivos no mesmo item, só o primeiro é arrastado.

O atalho global (⌃⌘V) pode ser trocado nos Ajustes.

## Estrutura

```
QuickClip/              app (barra de menus)
  App/                  inicialização, estado e preferências
  Core/                 histórico e persistência, sem AppKit (testado por Package.swift)
  Services/             monitor do clipboard, colagem, atalho global
  UI/                   painel flutuante, lista, pré-visualização, ajustes
  Screenshot/           captura de tela e editor de anotações
FinderSyncExtension/    item no botão direito do Finder
Config/                 Info.plist e entitlements
Tests/                  testes da lógica
```

## Decisões de projeto

- **Sem App Group.** A extensão só abre `quickclip://open`; não lê o histórico.
- **App principal sem Sandbox**, para colar com ⌘V sem restrições. A extensão do Finder é sandboxed, como o sistema exige.
- **JSON + arquivos** em `~/Library/Application Support/QuickClip`. O histórico não é criptografado.
- Itens fixados não contam no limite e sobrevivem a "Limpar histórico".

## Limitações

- O item do botão direito aparece no Desktop e no fundo das pastas, não sobre arquivos. Pastas sincronizadas (iCloud Drive e similares) podem não mostrá-lo.
- O Finder não aceita colar texto nem imagem. Aberto pelo botão direito, o item fica copiado para você colar em outro app.
