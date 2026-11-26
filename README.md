# GC Lower Third Automático para OBS

Script Lua para OBS Studio que cria uma única fonte Browser Source transparente e exibe automaticamente o nome do vídeo em reprodução em uma fonte **VLC Video Source**.

## O que faz

- Detecta uma fonte VLC em reprodução e lê o primeiro item da playlist (use uma playlist com um único vídeo por fonte).
- Remove a extensão do arquivo e mostra o nome do filme.
- Exibe “VOCÊ ESTÁ ASSISTINDO” em verde-limão, acima do título em branco.
- Anima o conjunto entrando pela esquerda e saindo pela esquerda ou direita.
- Permite configurar tempo visível, tempo fora da tela, duração da animação, saída e dimensões do canvas.
- Cria uma única Browser Source chamada `GC Lower Third Automático`; não cria fontes de texto separadas.

## Instalação

1. No OBS, abra **Ferramentas → Scripts**.
2. Remova versões anteriores do GC que criavam fontes separadas e adicione `gc_lower_third_automatico.lua`.
3. Confirme que a cena contém pelo menos uma fonte **VLC Video Source**.
4. Ajuste nas propriedades do script:
   - **Tempo na tela**: segundos que o GC fica visível (padrão 8).
   - **Tempo fora da tela**: segundos depois que termina de sair, antes da próxima entrada (padrão 292).
   - **Duração da entrada e saída**: duração em milissegundos para cada movimento (padrão 800; maior = mais lento).
   - **Direção da saída**: esquerda ou direita.
   - **Largura/altura do canvas**: devem corresponder à resolução base do OBS.
5. A fonte Browser criada pelo script deve estar na cena que vai ao ar. Ela pode ser posicionada como qualquer outra Browser Source.

## Observações

- O script foi preparado para um vídeo por playlist VLC, com apenas um vídeo tocando de cada vez.
- O nome exibido vem do caminho do arquivo da primeira entrada da playlist.
- Para testar, reproduza um arquivo numa fonte VLC e confira a cena ativa.
- Dependendo do OBS e do sistema, fontes de navegador podem exigir o plugin Browser Source integrado/instalado.

## Arquivos

- `gc_lower_third_automatico.lua` — script instalável no OBS.
