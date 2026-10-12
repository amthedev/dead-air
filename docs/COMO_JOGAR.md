# Como jogar o protótipo (Portão B)

_Protótipo em greybox da Missão 1, "A Ponte Norte". Duração: 25 a 40 minutos._

## Abrir o jogo

No Terminal:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path /Users/allanmatheus/jogo
```

- Abre o menu principal. Clique em **Novo jogo**.
- Para jogar em tela cheia, ative em **Configurações** ou no menu de pausa (Esc).

## Controles

| Ação | Teclado e mouse | Controle |
|---|---|---|
| Andar / correr | WASD / Shift | Analógico esquerdo / L3 |
| Olhar | Mouse | Analógico direito |
| Usar (console, documento) | **E** ou clique | A |
| Sair do console | **Q**, Tab ou botão direito | B |
| Lanterna | F | Y |
| Aguardar (acelera o tempo, no rádio) | segurar **T** | X |
| Robô: farol / voltar sozinho | L / R | RB / LB |
| Salvar / carregar rápido | F5 / F9 | — |
| Pausa e configurações | Esc | Start |

Dentro de um console, o mouse clica nas telas. No controle, o analógico move o cursor e o **A** clica.

## O que fazer (sem spoiler)

1. Você começa na **Sala de Rádio**. Leia as **anotações de turno** na mesa do rádio.
2. Às 03:02 alguém chama no rádio. Sintonize e responda.
3. Investigue antes de decidir. Para registrar algo no **Quadro de Sinais**, olhe (com o console em foco) para:
   - as câmeras;
   - os sensores;
   - o mapa;
   - os documentos do Arquivo;
   - a energia;
   - o robô na Oficina.
4. Proponha uma rota pelo rádio, usando o que você descobriu como argumento.
5. Tudo termina às 04:12, quando o Eco corta o sinal.

## Onde fica cada coisa

| Sala | O que tem |
|---|---|
| Rádio | Rádio, banco de câmeras, Quadro de Sinais, sensores da ponte, mesa de mapa |
| Arquivo (corredor, oeste) | Deck de fita (precisa de energia), livro de obras |
| Energia (corredor, sudoeste) | Gerador, distribuição de energia, disjuntor geral, quadro da rede da cidade |
| Oficina (corredor, sudeste) | Console do robô (túnel de serviço) |

## O que eu preciso saber de você

Responda com as suas palavras:

1. **Diverte?** É divertido investigar, cruzar as informações e decidir?
2. **O que confundiu?** Onde você ficou perdido ou não soube o que fazer?
3. **O que ficou chato?** Teve espera, repetição ou caminhada demais?
4. **O momento mais forte e o mais fraco.**
5. **Qual final você teve** (aparece na tela final) e por que tomou aquela decisão.

**Dica de teste:** jogue uma vez sem pressa. Se quiser, jogue de novo tentando outra rota (são 3 viáveis e 1 armadilha).

## Limitações conhecidas deste protótipo (não são bugs)

- **Visual:** tudo é greybox (caixas e cores provisórias), exceto os 8 modelos do Meshy.
  - A Hellem e as ruas da cidade são formas simples.
  - O robô é uma caixa.
- **Hellem:** sem voz, como você decidiu. Ela fala por legendas com ruído de rádio processado.
- **Gravações:** só a fita da CAM-01 tem gravação recuperável. O arquivo da CAM-02 (Hellem passando no pátio às 02:10) fica para a próxima iteração.
- **Desempenho:** foi medido só neste Mac (veja `STATUS.md`). Steam Deck e PC médio ainda não foram medidos.
