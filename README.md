# Linha de Fogo

Jogo de guerra em primeira pessoa para PC, com visual low poly e missões curtas em cenários diferentes. O nome é provisório.

**Situação atual** — A campanha começa em uma ilha com acesso ao porta-aviões. Deserto, Planície, Selva, Mar e Cidade Sitiada têm versões diurnas e noturnas. As operações Sombra e Zona Morta acontecem apenas à noite. Zona Morta é uma missão opcional em outra ilha.

## Como jogar

Dê dois cliques em `Jogar.bat`. É preciso ter o Godot 4.8 instalado:

```
winget install GodotEngine.GodotEngine
```

Em uma cópia nova do repositório, abra `project.godot` no editor uma vez e espere a importação dos recursos antes de usar `Jogar.bat`.

| Tecla | Ação |
|---|---|
| W A S D | Mover |
| Shift | Correr |
| Ctrl ou C | Agachar |
| Espaço | Pular |
| Mouse esquerdo | Atirar |
| Mouse direito | Mirar |
| R | Recarregar |
| 1, 2, Q ou roda do mouse | Alternar entre a arma principal e a pistola |
| G | Granada |
| E | Usar: munição, explosivo, documentos, embarque |
| N | Ligar ou desligar a visão noturna nas missões à noite, a pé ou em qualquer veículo |
| Esc | Pausar e abrir as opções |
| F1 | Sigam-me! |
| F2 | Defendam esta posição! |
| F3 | Mostrar ou esconder o FPS (também nos menus) |
| F4, T ou clique da rodinha | Atacar o alvo na mira. No chão ou em uma superfície fixa, o especialista dispara um único foguete. |
| F5 | Alternar silêncio do rádio e suspensão dos disparos aliados |
| F11 | Alternar tela cheia |

Estas são as teclas padrão. Quase todas podem ser trocadas nas opções.

### Opções

O botão **Opções** fica na tela inicial e na pausa. Tudo é gravado na hora.

| Aba | O que ajusta |
|---|---|
| Controles | Sensibilidade do mouse e legendas |
| Teclas | Até três teclas ou botões do mouse por ação. Se a tecla escolhida já tiver dono, ela passa para a ação nova, e a tela avisa de onde saiu. Só Esc, F3 e F11 são fixas |
| Vídeo | Qualidade (Baixa, Média ou Alta), resolução do cenário, campo de visão, tela cheia, V-Sync e contador de FPS |
| Som | Volume geral, dos efeitos e das falas |

As dicas na tela e nos menus mostram as teclas que você escolheu.

### A base

Escolha **Começar a campanha** ou **Continuar a campanha** para entrar na ilha. Os cartões na tela inicial continuam dando acesso rápido às missões, com a equipe padrão e sem a carga extra do planejamento.

1. Siga até a mesa no setor **01 / Operações** e pressione **E**. O mapa também abre com **Esc → Mapa das missões**.
2. Selecione o destino, o período e a dificuldade. Nas missões a pé, escolha uma arma que você possui e leve um carregador extra ou duas granadas adicionais. O arsenal da ilha vende armas e equipamentos. O alojamento mostra sua carreira.
3. No Deserto, na Planície, na Cidade e na Zona Morta, escolha um nome por especialidade. Passe o mouse sobre o nome para conferir a experiência e a habilidade. Use **Ninguém** nas vagas que quiser deixar livres ou nas três para sair sozinho.
4. Abra **Equipar esquadrão** para definir a carga de cada aliado. Em **Arma e deslocamento**, confira sua arma, a carga extra e a rota. O resumo acima do botão de confirmação mostra quem vai e o que cada um leva.
5. Confirme o plano e siga o marcador até o embarque. Segure **E** para partir. Até lá, você pode voltar à mesa e rever as escolhas. **Esc** descarta as mudanças ainda não confirmadas.

### Viagem e retorno

Como passageiro, acompanhe a partida em 3D e o trajeto abreviado no mapa. Use **V** para mudar a câmera e **Espaço** para pular a viagem. **Esc** pausa o deslocamento. Se você remapeou os controles, siga as teclas indicadas na tela.

Para **atirar pela porta do helicóptero** durante o voo em 3D, use o **botão direito** para mirar ou o **esquerdo** para disparar com a arma equipada. Os dois levam direto à porta lateral, inclusive na pilotagem manual. Mova o mouse para apontar, use **R** para recarregar, **1** ou **2** para trocar de arma e **V** para voltar à câmera anterior. As granadas ficam guardadas a bordo.

No **Deserto**, o helicóptero deixa a equipe a oeste. Para assumir os comandos, marque **Pilotar o helicóptero** no plano da missão. O rumo é fixo e a travessia de 185 km continua abreviada. Use **V** para alternar entre a câmera traseira e a vista de cima. Para pular a viagem como piloto, pressione **E** novamente.

1. Segure **Espaço** para subir até pelo menos 24 m e **W** para avançar até a saída da ilha. O voo horizontal é liberado a partir de 16 m.
2. No Deserto, use **WASD** para levar a seta até o círculo do indicador de pouso. Luzes verdes delimitam a zona no chão. O helicóptero reduz a velocidade ao se aproximar e se estabiliza sobre o centro.
3. Segure **Ctrl** ou **C** para descer até o desembarque. A assistência impede o pouso fora da zona.

Pela rota **Navio e veículo · Sul**, escolha o veículo na mesa de operações. O marcador leva até a vaga dele na garagem. Segure **E** ao lado do veículo para embarcar no navio.

| Veículo | Como a equipe viaja | Características |
|---|---|---|
| Caminhão | Até três aliados a bordo | Transporte sem armamento |
| Jipe | Os aliados seguem a pé no Deserto | Mais rápido, com metralhadora |
| Blindado | Até três aliados a bordo | Metralhadora e proteção contra armas leves |

Marque **Chegar ao volante** para assumir a direção na estrada sul logo após a travessia. Use **WASD** para dirigir, **V** para trocar a câmera e **E** para sair. Os aliados a bordo desembarcam com você. Se preferir ir como passageiro, acompanhe a chegada e pressione **E** junto ao veículo estacionado para assumir a direção.

Na aproximação do Deserto, os guardas começam a agir ao primeiro disparo ou no desembarque. Você pousa com a munição restante. Os tiros dados na ilha não gastam a carga da missão. O cronômetro começa quando você chega ao solo ou assume o volante. Pular a viagem e reiniciar a missão preservam a equipe, a carga, o veículo e a escolha de quem dirige.

Após vencer no Deserto pela campanha, escolha **Voltar à base** para acompanhar o pouso no heliponto da ilha com os sobreviventes. A retirada usa o helicóptero nas duas rotas. Se você abandonar a missão ou voltar após uma derrota, o retorno é direto.

A Planície e a Cidade usam a garagem, a Selva usa o heliponto, o Mar usa o porto e a Operação Sombra usa a pista. Nessas missões, você assume o controle logo após a partida e o mapa de viagem. **Reiniciar missão** preserva a preparação e dispensa o trajeto.

### O porta-aviões

Use **E** no porto da ilha ou escolha **Ir ao porta-aviões** na tela inicial. No convés, o marcador **Ilha** indica o transporte de volta. A casinha ao lado da torre leva às salas, um andar abaixo. O mapa do navio também permite planejar missões. A confirmação leva você à ilha para embarcar.

| Lugar | O que fazer |
|---|---|
| Convés | Ver a tripulação trabalhando, os caças pousando e decolando e os helicópteros que trazem e levam soldados |
| Arsenal | Pegar emprestada ou comprar uma arma da parede, personalizá-la na bancada e comprar equipamentos nas estantes |
| Campo de treinamento | Atirar em alvos parados e móveis, com munição que não acaba |
| Sala de operações | Escolher a missão e o período em um mapa, com as estrelas e o melhor tempo de cada uma |
| Alojamento | Ver a carreira, o esquadrão, as 20 medalhas, os segredos e os dossiês |
| Hangar | Conhecer nove veículos e abrir a ficha de cada um. O elevador do fundo leva de volta ao convés |

A pé na base, a arma só sai do coldre no campo de treinamento. Para treinar, vale qualquer arma da parede do arsenal: um toque em **E** pega emprestada a que ainda não é sua, e segurar **E** compra. A emprestada não vai para as missões. No campo, o console ao lado das cabines começa um desafio de 45 segundos: quanto mais longe o alvo, mais pontos, e a cabeça vale o dobro. O recorde fica gravado.

Durante uma missão, use **Esc → Voltar à base**. O **Mapa das missões** também abre pelo Esc na base.

### Treinamento de veículos

O campo de instrução fica a leste da ilha: atravesse a pista pela faixa de pedestres e siga o aterro. Aperte **E** no balcão do instrutor, ao lado do tanque ou do helicóptero. O caça se treina no porta-aviões, na placa ao lado da catapulta. De qualquer lugar da base, **Esc → Treinamento de veículos** abre a mesma tela.

O treinamento é opcional: nenhuma missão depende dele. Os foguetes e os mísseis não acabam, e o veículo é refeito se for destruído. Cada um tem os mesmos números das missões.

| Veículo | Exercícios |
|---|---|
| Tanque | Pista de obstáculos, torre e canhão, alvos em movimento |
| Helicóptero | Decolar e pousar, voo parado, voo entre obstáculos, disparo de foguetes |
| Caça | Decolagem, manobras aéreas, mira travada e mísseis, combate aéreo, pouso no porta-aviões |

Comece por qualquer exercício: os seguintes vêm em sequência. No **Treino livre**, os alvos voltam sempre e o relógio não corre. Para trocar de exercício, recomeçar ou sair, use **Esc**. Sair do veículo com **E** também encerra o treino.

A **prova cronometrada** junta todos os exercícios do veículo. O relógio começa no primeiro movimento, e os erros somam segundos: 2 por cone derrubado, 5 por batida do helicóptero, 10 pelo tanque ou helicóptero refeito e 20 pelo caça abatido. O melhor tempo fica gravado.

| Prova | Ouro | Prata | Bronze |
|---|---|---|---|
| Tanque | 1:50 | 2:30 | 3:30 |
| Helicóptero | 1:40 | 2:15 | 3:15 |
| Caça | 1:50 | 2:30 | 3:30 |

O ouro nas três provas rende a medalha **Piloto Completo**.

**Peças da bancada.** Cada arma guarda a própria montagem, que vale no treino e nas missões. Toda peça tem um custo, menos a pintura.

| Peça | Efeito | Custo | Armas |
|---|---|---|---|
| Silenciador | Ouvido a um terço da distância, sem clarão | 15% menos dano | Todas, menos o lança-foguete |
| Compensador | Um terço menos recuo | Mais barulho, e a mira sobe mais devagar | Todas, menos o lança-foguete |
| Mira ampliada | Aproxima mais o alvo | A mira sobe mais devagar | Fuzil e metralhadora |
| Carregador estendido | Um terço a mais de munição na arma | Recarga e passo mais lentos | Todas, menos o lança-foguete |
| Pintura | Areia, Selva, Noite ou Neve | Nenhum | Todas |

### Carreira

Cada vitória rende experiência e dinheiro, inclusive ao repetir uma missão. O jogo grava tudo sozinho ao fim de cada missão, a cada compra e a cada dossiê recolhido. O mapa da ilha destaca a próxima missão da campanha.

- **Patentes:** são 14, de Recruta a General. Cada promoção rende $ 200 e algumas liberam armas e equipamentos.
- **Estrelas** — A primeira é por cumprir a missão, a segunda pelo tempo e a terceira por uma regra própria da missão, como não ficar com menos de 50% da vida. As instruções mostram as três. Dia e noite contam à parte, em um total de 36.
- **Objetivos secretos:** dois por missão. As instruções dão só uma pista, e o texto aparece depois de cumprido. Só valem com vitória.
- **Dossiês:** três por missão, com uma pista do lugar. O marcador aparece a 12 m. Eles continuam com você mesmo que a missão fracasse, e juntos contam quem é a Legião Cinzenta.
- Há **20 medalhas**. Cada uma rende $ 150.

O dinheiro compra armas, peças da bancada e equipamento permanente em **Equipamentos**, nos menus ou nas estantes do arsenal. No começo, você tem o fuzil e a pistola. Quem já jogava antes da carreira mantém a arma e as peças que estava usando.

| Dificuldade | O que muda | Recompensa |
|---|---|---|
| Recruta | Menos dano e inimigos lentos, com pontaria ruim | 70% |
| Soldado | O equilíbrio original | 100% |
| Veterano | Mais dano, mais pontaria e três soldados atirando ao mesmo tempo | 140% |
| Elite | Notam depressa, erram pouco, atiram em quatro, e a vida demora a voltar | 200% |

Escolha a dificuldade nas instruções da missão. A primeira vitória em cada período e dificuldade rende um bônus.

### Esquadrão permanente

No **Deserto**, na **Planície**, na **Cidade** e na **Zona Morta**, até três aliados acompanham você. O painel indica quem está a bordo do caminhão ou do blindado. No jipe e no tanque, os aliados seguem a pé e podem ficar para trás. A equipe de resgate da Selva continua com sua própria missão.

Na ilha ou no porta-aviões, abra **Carreira → Esquadrão** no alojamento. Cada ficha mostra o nível, a experiência, a habilidade atual, a próxima melhoria, as missões, as vitórias e as baixas. O painel de combate e as legendas do rádio usam o sobrenome de cada soldado.

| Especialidade | Soldados disponíveis | Melhoria por nível | No nível 4 |
|---|---|---|---|
| Médico | Caio Lima ou André Reis | +3 de vida por cura | 39 de vida |
| Atirador de elite | Bruno Vaz ou Tiago Luz | +3 pontos percentuais de precisão | 94% de precisão |
| Explosivos | Raul Cruz ou Diego Melo | 0,5 s a menos para recarregar o foguete | 4 s de recarga |

Cada novo plano começa com **Lima, Vaz e Cruz**. Os cartões de acesso direto usam esse trio com os níveis e equipamentos atuais. Reiniciar preserva os nomes escolhidos, mesmo se alguém caiu. A reserva mantém sua ficha até você escalá-la.

Cada vitória rende **75 XP** a cada soldado que participou e **25 XP extras** a quem terminou de pé. Os níveis 2, 3 e 4 exigem 100, 300 e 600 XP acumulados. A melhoria vale a partir da próxima partida. O nível para em 4 e a ficha continua somando XP. A experiência dos soldados é separada da sua patente e independe da dificuldade.

O relatório mostra o ganho de cada participante. A derrota registra a participação e as baixas, sem XP. Abandonar ou reiniciar antes do resultado não conta como participação. Voltar à ilha ou reiniciar depois do resultado não repete o pagamento. Vencer uma nova partida rende XP novamente. **Não há perda permanente.** Quem cai fica fora daquela tentativa e volta com a vida cheia na próxima.

#### Equipamento individual

Na mesa de operações, selecione **Equipar esquadrão**. Cada soldado pode ir **Leve** ou levar um item gratuito. Com o item, ele se move **10% mais devagar a pé**. A escolha vale apenas para aquele soldado e não consome seu dinheiro, sua carga extra nem seus equipamentos pessoais.

| Carga | Quem pode usar | Efeito |
|---|---|---|
| Leve | Todos | Velocidade normal, sem item extra |
| Colete | Todos | Reduz o dano recebido em 20% |
| Curativo | Todos | Recupera 35 de vida automaticamente quando o soldado fica com 40 ou menos, uma vez por tentativa. Não reanima quem caiu |
| Bolsa médica | Médico | Diminui o intervalo entre curas de 9 para 7 segundos |
| Luneta | Atirador de elite | Aumenta o alcance de 135 para 160 m |
| Porta-foguetes | Explosivos | Encurta a recarga em 1 segundo além do bônus de nível. Mantém os intervalos de segurança dos disparos por conta própria |

Troque os nomes à esquerda para comparar as cargas. **Confirmar plano** grava só os itens dos soldados escalados. Por exemplo, Luz pode levar luneta enquanto Vaz mantém o colete na reserva. A ficha no alojamento e o painel de combate mostram o equipamento. Ao reiniciar, o soldado recebe um curativo novo se tiver escolhido esse item.

#### Especialidades e ordens

- O **médico** procura quem está mais ferido por perto, inclusive você. No nível 1, sem a bolsa médica, recupera até 30 de vida a cada 9 segundos e precisa chegar a 4,5 m, sem obstáculos no caminho.
- O **atirador de elite** cobre a equipe a até 135 m ou 160 m com a luneta. Todos revidam quando o inimigo dá o alarme.
- O **especialista em explosivos** lança foguetes contra alvos marcados. Depois do alarme, também dispara sozinho contra tanques e grupos de 2 ou mais inimigos juntos, com um aviso no painel. Contra inimigos isolados, usa uma submetralhadora a até 40 m. Só derruba paredes com a sua ordem. Use F4 nos sacos de areia da entrada do acampamento, em paredes de alvenaria, cercas, canhões ou blindados. Mantenha a equipe a pelo menos 9 m do alvo. Você também pode marcar a antena com F4.

**F1** reúne o grupo. **F2** fixa a defesa onde você está. **F4** dá prioridade ao alvo na mira por até 20 segundos. Quando ele cai, os soldados voltam à ordem anterior. F1 e F2 também cancelam o ataque.

**F5** silencia o rádio e suspende o fogo sem interromper o movimento nem a cura. Pressione F5 novamente ou marque um alvo válido com F4 para liberar o fogo. As legendas do rádio seguem a opção de legendas no menu.

Acompanhe a ordem, a vida e a distância de cada soldado acima da sua barra de vida. Tiros inimigos e explosões podem derrubá-los. Só os sobreviventes embarcam com você na extração do Deserto.

### Missões noturnas, clima e visão noturna

Na linha da missão, escolha **Dia** ou **Noite**. O botão da noite indica o clima. Confira as instruções, escolha a arma quando disponível e selecione **Começar missão**. Os objetivos são os mesmos nos dois períodos. Para mudar o período, use **Esc → Escolher outra missão**.

O visor começa desligado. Pressione **N** para clarear as sombras e novamente para voltar às cores normais. Veja o estado no canto superior direito. A mira, os marcadores e os avisos de ameaça mantêm suas cores. **V** continua trocando a câmera dos veículos. Pausar ou embarcar preserva o visor. Reiniciar mantém o período e desliga o visor.

| Missão | Clima à noite | Referências para se orientar |
|---|---|---|
| 1 · Deserto | Vento de areia | Torres iluminadas na entrada, luz vermelha na antena, lampião na mesa dos documentos e luzes no posto, na aldeia, no depósito e no oásis |
| 3 · Planície | Neblina | Luzes na base e marcadores com a distância até cada canhão |
| 4 · Selva | Chuva | Luzes verdes na área de resgate e âmbar no heliponto da base |
| 5 · Mar | Névoa marítima | Catapulta com luzes âmbar e pista de pouso com luzes azuis e verdes |
| Operação Sombra | Chuva e neblina | Parabólicas sobre os terminais e luzes verdes no caminhão de extração |
| Cidade Sitiada | Neblina | Letreiros do mercado, da clínica e do cinema, semáforos da avenida e luzes verdes do caminhão |
| Zona Morta | Chuva e neblina | Farol a oeste, laboratório ao norte e heliponto com balizas verdes ao sul |

À noite, os guardas enxergam você a pé a distâncias menores. No deserto, por exemplo, o alcance de uma patrulha cai de 58 m para cerca de 38 m. Agachar ainda atrasa a identificação. O visor é passivo e não denuncia sua posição. Tiros, explosões e gritos continuam audíveis. Veículos continuam fáceis de detectar e a chuva não afeta radares ou mísseis.

### Controles dos veículos

Na **Planície**, procure os veículos junto ao tanque na base. Na **Selva**, siga o marcador da lancha até o rio. Use **E** para entrar ou sair, **V** para alternar a câmera e **WASD** para dirigir. Os objetivos principais continuam usando o tanque e o helicóptero.

| Veículo | Uso |
|---|---|
| Jipe militar | Mire com o mouse e use o botão esquerdo ou Espaço para disparar a metralhadora. |
| Caminhão | Leva até três aliados. Ao entrar, embarcam os companheiros em modo Seguir a até 22 m. Eles desembarcam quando você sai. |
| Blindado | Transporta o esquadrão como o caminhão, resiste a armas leves, tem metralhadora e lança fumaça com G. |
| Moto | É o veículo terrestre mais rápido e tem pouca proteção. |
| Drone | Use WASD para voar, Espaço para subir e Ctrl para descer. O visor marca contatos com linha de visão a até 155 m. E devolve o controle ao operador na base. |
| Lancha | Siga as curvas do rio. A metralhadora usa os mesmos controles do jipe. |

Os veículos de rodas só viram andando, e a direção se inverte na ré. **Ctrl** ou **C** puxa o freio de mão, que solta a traseira nas curvas. O olhar acompanha a curva, mas fica preso ao alvo enquanto você mira ou atira. Bater tira vida, e árvores freiam os veículos leves. A partir de 18 km/h, dá para atropelar soldados. Ladeiras reduzem a velocidade, e lombadas podem tirar as rodas do chão.

Impactos diretos na parte baixa das laterais do tanque podem quebrar a esteira e imobilizá-lo por cinco segundos. Acertos no motor reduzem a potência. Após seis segundos sem sofrer dano, o motor começa a se recuperar. A fumaça escurece quando o motor ou o casco está em estado crítico.

No tanque:

| Tecla | Ação |
|---|---|
| W A S D | Dirigir: W anda para o lado que você está olhando, S recua, A e D viram |
| Mouse | Mirar (a torre leva um tempo para acompanhar) |
| Mouse esquerdo | Canhão |
| 1, 2, Q ou roda do mouse | Munição explosiva (infantaria e canhões) ou perfurante (blindados). Trocar custa parte da recarga |
| G | Cortina de fumaça na direção do olhar: tapa a visão dos inimigos por 9 s e recarrega em 22 s |
| Mouse direito | Luneta |
| Espaço | Metralhadora (esquenta e trava se abusar) |
| V | Alternar entre escotilha e câmera externa |
| E | Entrar e sair |

Depois de um tiro em um blindado, o aviso perto da mira diz se ele pegou na frente, na lateral ou na traseira. O losango indica onde mirar em um veículo em movimento, no tanque e nos foguetes do helicóptero. Os blindados inimigos param de frente para você, procuram os lados do seu tanque e recuam para recarregar quando estão com pouca vida.

No helicóptero:

| Tecla | Ação |
|---|---|
| W A S D | Voar para a frente, para trás e para os lados |
| Mouse | Apontar: o nariz acompanha o olhar |
| Espaço | Subir |
| Ctrl ou C | Descer e pousar |
| Mouse esquerdo | Metralhadora |
| Mouse direito | Foguetes (recarregam sozinhos) |
| Shift | Impulso: 45% mais rápido por até 2,5 s |
| G | Iscas contra mísseis (recarregam em 8 s) |
| V | Alternar entre cabine e câmera externa |
| E | Entrar e sair, com o helicóptero pousado |

No caça:

| Tecla | Ação |
|---|---|
| Mouse | Apontar: o nariz persegue o olhar |
| W | Decolar e acelerar |
| S | Frear (devagar vira mais) e pousar, com o aviso na tela |
| A D | Escorregar para os lados |
| Mouse esquerdo | Canhão |
| Mouse direito | Míssil, quando o alvo estiver travado |
| Shift | Curva fechada por até 2,5 s, perdendo velocidade |
| G | Iscas contra mísseis (recarregam em 8 s) |
| V | Alternar entre cabine e câmera externa |
| E | Entrar e sair, parado no convés |

## O jogo

Você é membro de uma força especial que combate uma organização terrorista fictícia. A base fica em uma ilha e o porta-aviões próximo oferece treino e personalização de armas.

**Ciclo da campanha** — Ilha → planejamento → embarque → missão → recompensa → retorno à base

### Decisões tomadas

- **Um jogador.** Multiplayer fica fora da primeira versão, porque complica quase todos os sistemas.
- **Primeira pessoa**, com foco em ação e não em simulação.
- **Low poly**, com mapas médios e missões curtas.
- **Godot 4**, com o código em GDScript.

### Armas

Nas instruções das missões com trechos a pé, você escolhe a arma principal. A pistola silenciada e três granadas (cinco com o cinto) vão sempre junto. A escolha fica gravada, e a tela de resultado tem o botão "Arma e dificuldade". As armas além do fuzil precisam ser compradas.

As mãos acompanham o recuo, a troca de arma e a recarga. A barra junto à munição indica quando a recarga termina. Na escopeta, a barra vale para um cartucho. Se já houver munição, clique para interromper e atirar. Se apertar R enquanto a telha ou o ferrolho ainda estiver em movimento, o jogador termina o gesto e começa a recarga.

Para ver o ferrolho do rifle de precisão, solte a mira logo depois de atirar. A pistola fica aberta ao esvaziar. Trocar de arma ou lançar uma granada interrompe a recarga e preserva os cartuchos já inseridos. Ao embarcar antes de soltar a granada, o jogador a guarda.

| Arma | Munição | Ouvida a | Para quê |
|---|---|---|---|
| Fuzil | 30 + 120 | 65 m | Qualquer distância |
| Escopeta | 7 + 35 | 70 m | Mata com um tiro de perto; de 15 m em diante, perde força. Recarrega um cartucho por vez, e atirar interrompe |
| Rifle de precisão | 5 + 25 | 90 m | Luneta, e um tiro no corpo derruba todos, menos o blindado pesado de frente; lento, e impreciso sem a luneta |
| Metralhadora | 100 + 100 | 80 m | Fogo contínuo; pesada, com recarga de 4,4 s |
| Lança-foguete | 1 + 5 | 75 m | Grupos, veículos e canhões; o estouro também fere quem atira |

### Combate e cobertura

- A pé, você ouve de que lado uma bala inimiga passa a menos de 3,2 m da cabeça. Paredes e veículos entre você e a trajetória abafam a passagem. Um acerto direto continua com o aviso vermelho de dano.
- Sob uma rajada próxima, a visão escurece nas bordas, a câmera inclina um pouco e dá para ouvir o coração. Ao sair da linha de fogo, o efeito some em até 1,2 s. A supressão não reduz a vida nem a precisão.
- Os soldados reagem ao ponto atingido. O tronco gira com um tiro no ombro, o joelho cede com um tiro na perna e a placa do blindado amortece o impacto. A direção do disparo influencia a queda. Os infectados também reagem durante a corrida e os ataques.
- Granadas, foguetes e tiros de canhão abrem brechas nas casas de alvenaria do Deserto e da Planície e nas ruínas do Deserto e da Selva. Mire entre o canto e a porta ou janela. O teto e os pilares ficam de pé.
- A parede ainda protege da explosão que a derruba. Depois, tiros e soldados podem atravessar a abertura. Com o esquadrão, use **F4** para pedir ao especialista que abra a passagem.
- Tiros deixam marcas na superfície atingida. As armas do jogador e dos soldados próximos ejetam cápsulas que quicam no chão. Explosões perto do solo lançam destroços e levantam uma onda de poeira.
- Nas casas e abaixo do convés, os disparos e os passos reverberam e o vento fica mais baixo. Isso não muda o alcance da audição dos guardas.
- Quando o helicóptero voa baixo, o vento das pás inclina o capim das zonas de pouso, as samambaias e as copas da selva.

### Missão 1: deserto

1. Derrube a antena de rádio e pegue os documentos na casa do oficial, em qualquer ordem. Acerte o mastro com a bazuca ou marque-o com F4 para o especialista. Também vale armar o explosivo na base (segure E) ou detonar uma granada ou foguete aliado a até 3,5 m da base. A explosão atrai reforços.
2. Fuja para a zona de pouso, a oeste do leito seco, e solte a fumaça.
3. Resista até o helicóptero pousar e embarque. Você fica na porta direita e pode continuar atirando durante a decolagem.

O mapa tem 300 m de lado. O acampamento fica no centro, cercado por um muro. Dá para entrar pelo sul, que é aberto, pelos portões leste e oeste, por uma brecha ao norte ou abrindo passagem no muro com uma explosão.

| Lugar | Onde fica | Para que serve |
|---|---|---|
| Posto de controle | Na estrada do sul, depois da rocha | Primeiro contato de quem vem pela estrada |
| Aldeia | A sudoeste do acampamento | Seis casas para avançar protegido pelo flanco; há um vigia no telhado |
| Leito seco | De norte a sul, a oeste | Caminho rebaixado para contornar ou fugir fora da vista; a estrada o cruza por um aterro |
| Forte em ruínas | No morro ao norte | O melhor ponto de tiro, por cima do muro do acampamento |
| Depósito de combustível | A leste | Corredores de contêineres, uma torre e um blindado pesado |
| Oásis | A sudeste | Parada com munição e pouca guarda |
| Cargueiro caído | A sudoeste, além do leito seco | Munição e cobertura, sem patrulhas |

Só o acampamento é obrigatório. Todos, menos o leito seco, têm munição, e a aldeia, o forte e o depósito escondem os dossiês. Quem está longe só se envolve se ouvir você.

Não é preciso eliminar todos. O fuzil é ouvido a 65 m, e a pistola silenciada, a 9 m. Um arco amarelo em volta da mira avisa que alguém está começando a notar você.

### Tipos de inimigo

| Tipo | Como reconhecer | O que faz | Como vencer |
|---|---|---|---|
| Soldado | Faixa vermelha e fuzil | Patrulha, atira em rajadas e coordena ataques pelos flancos | Mude de cobertura e vigie os lados |
| Lança-foguete | Tubo no ombro | Ameaça tanques e helicópteros | Acerte antes que ele mire |
| Atirador de elite | Capa cor de areia, fuzil longo e laser vermelho | Um tiro forte, de até 110 m | Ande de lado ou se esconda enquanto o laser estiver em você; acertá-lo desfaz a mira |
| Blindado pesado | Placas de aço, capacete e metralhadora | Avança devagar com rajadas longas e não foge de granada | Cabeça, lados ou costas: a placa da frente corta o dano pela metade |
| Oficial | Boina vermelha e antena nas costas | Com combate por perto, se esconde e chama reforços pelo rádio, até duas vezes | Mate-o antes do alarme, ou siga o marcador vermelho: a chamada leva 7 s, e feri-lo a faz recomeçar |

No deserto, o atirador fica na torre da direita, o blindado ronda a antena e o oficial guarda os documentos; outro blindado vem com os reforços da zona de pouso. Na planície, há um oficial no posto de comando. A selva ainda usa só os dois primeiros tipos.

### Táticas da infantaria

Depois do grito de alerta, dois soldados podem abrir pelos lados e tentar fechar o cerco por trás. Se perderem você de vista, podem preparar uma emboscada nas saídas da sua última posição conhecida. Evite voltar pelo mesmo caminho.

Se você se esconder perto de onde foi visto, um soldado pode jogar uma granada por cima da cobertura. O marcador vermelho **GRANADA!** mostra a distância e o anel se completa no momento da explosão. Cada soldado leva uma granada. O grupo espera pelo menos 10 segundos entre lançamentos.

Feridos ou em desvantagem numérica, os soldados recuam e procuram abrigo. Pelo rádio, cada um pode chamar até dois patrulheiros próximos uma vez. Os oficiais continuam podendo trazer reforços de fora.

### Falas dos inimigos

Os soldados falam em português quando ouvem um barulho, veem você, perdem você de vista, fogem de uma granada, perdem um companheiro, chamam reforços ou desistem da busca. O som vem de onde o soldado está, e a legenda pode ser desligada nos menus.

O alarme corre pela voz: quem vê você leva 0,8 s para gritar, e só então os companheiros a até 30 m ficam sabendo. Quem morre antes de gritar não avisa ninguém, mas o corpo ainda chama a atenção de quem está a até 8 m.

### Missão 2: planície (primeira versão)

1. Entre no tanque e destrua os seis canhões antitanque.
2. Vença o contra-ataque dos blindados.
3. Destrua o posto de comando, ao norte.

A blindagem é forte na frente e fraca atrás, e se repara sozinha depois de 6 s sem levar tiro. O tanque derruba árvores, cercas e sacos de areia, e colinas e destroços servem de cobertura. Os soldados com lança-foguete são a ameaça da infantaria.

Cada canhão antitanque é operado por dois soldados: o artilheiro mira e o municiador recarrega. Se o artilheiro cai, o outro assume e recarrega mais devagar. Sem guarnição, o canhão para de atirar e o marcador avisa, mas ainda é preciso destruí-lo. A pé, dá para chegar por trás sem ser visto. Quem opera o canhão foge do tanque e das granadas, pega o fuzil se você chegar perto e volta ao posto quando o perigo passa.

### Missão 3 · Selva

1. Decole e destrua os três radares em qualquer ordem. O **depósito** fica a oeste, a **cachoeira** a leste e a **serra** ao norte.
2. Procure a **ponte vermelha** na curva do rio a noroeste. A oeste da ponte, pouse entre as marcas verdes diante das ruínas e espere os quatro soldados embarcarem.
3. Volte ao heliponto de luzes amarelas, ao sul. Um helicóptero inimigo tenta impedir o retorno. No chão, a equipe desce e corre para as barracas.

Ao sair da base, siga pela abertura à esquerda para chegar ao depósito ou vire à direita para acompanhar o rio. As encostas ajudam a quebrar a linha de visão dos radares. Em voo baixo, o helicóptero antecipa a subida sobre a ponte e a cachoeira. De lancha, passe pelo vão central.

Solto, o helicóptero para no ar e mantém a altura, e sobe sozinho diante de morros, mas não desvia de árvores. Os radares guiam os mísseis do local: sem radar, os lançadores ficam cegos. Contra um míssil, solte iscas ou desça para trás das árvores. A fuselagem se repara depois de 6 s sem levar dano.

Os canhões antiaéreos também têm dois soldados: um sentado, que mira, e outro na plataforma, que recarrega. Quem os abate cala o canhão sem precisar destruí-lo, mas o objetivo secreto das defesas ainda pede a destruição.

### Missão 4: mar (primeira versão)

1. Entre no caça e decole do porta-aviões.
2. Derrube as três ondas de atacantes. Os bombardeiros miram o porta-aviões, e os caças miram você.
3. Afunde o navio inimigo, ao norte.
4. Volte pelo marcador de aproximação, atrás do porta-aviões, e segure S: o pouso é automático.

Perder o porta-aviões é derrota. O caça não deixa bater no mar nem nos morros e volta sozinho se sair da área. Para travar um míssil, mantenha o alvo perto da mira por cerca de 1 s. Contra um míssil, solte iscas ou faça uma curva fechada e contínua quando ele chegar perto; frear só ajuda o míssil. O navio perde os mísseis se o radar dele cair, e os canhões antiaéreos dele param sem os dois soldados que os operam.

### Operação Sombra

1. Escolha **Operação Sombra → Somente à noite**. Você entra sozinho no depósito. Pressione **N** para revelar os sinais dos terminais Oeste e Leste.
2. Escolha por onde entrar. A torre vigia o portão, mas há brechas nos muros laterais. Use os contêineres para se esconder das patrulhas.
3. Com o visor ligado, segure **E** por dois segundos perto de cada painel, em qualquer ordem. Desligar o visor ou se afastar interrompe a cópia em andamento.
4. Volte às luzes verdes e segure **E** para embarcar no caminhão. O marcador de extração funciona mesmo com o visor desligado.

O primeiro guarda que gritar por ajuda chama dois reforços. Ainda dá para escapar com os dados. Se ninguém der o alarme, a tela de vitória registra a infiltração silenciosa.

### Cidade Sitiada

1. Escolha **Cidade Sitiada** na tela inicial ou planeje a operação na ilha e embarque na garagem. Você começa a pé, ao sul da avenida.
2. Encontre **Rosa no mercado**, **Bento na clínica** e **Íris no cinema**, em qualquer ordem. Um atirador vigia a avenida da marquise do cinema. Use carros e barreiras como cobertura ou passe pelas vielas até as portas dos fundos.
3. Segure **E** por **1,2 segundo** perto de cada refém. O civil passa a seguir você. O painel mostra a distância e, se ele se ferir, a vida restante. Tiros dos dois lados e explosões podem atingir civis. Se um deles morrer, a missão fracassa.
4. Volte às luzes verdes do caminhão e aguarde o embarque. Você pode fazer várias viagens. Quem já embarcou está protegido. A missão termina assim que os três estiverem a salvo, mesmo que ainda haja inimigos.

As paredes laterais dos três prédios podem ser abertas com explosivos. O especialista evita disparar foguetes a menos de 9 m de um civil. Para ganhar as três estrelas, conclua o resgate em até cinco minutos sem deixar sua vida cair abaixo de 40%.

### Operação Zona Morta

Selecione **Zona Morta → Só à noite** na tela inicial ou escolha **Operação Zona Morta** na mesa e embarque no porto. A lancha desembarca você na Ilha do Farol. A operação dá recompensas e tem dossiês próprios. A campanha continua indicando o próximo destino regular.

1. Encontre o cartão na delegacia e ligue o gerador em qualquer ordem. Segure **E** junto a cada objetivo. Para preparar um desvio, religue também o painel **Farol** ao lado do gerador.
2. Use **N** para enxergar na neblina. Tiros e corridas atraem infectados. **F5** suspende o fogo dos aliados. Quando a garganta do Gritador pulsar, acerte um tiro forte para interromper o chamado. Num raio de 22 m, o grito transforma até três infectados comuns em Corredores. Cada transformação substitui um reforço. As marcas nos ombros piscam durante os 2,8 segundos da mudança. Mire na cabeça abaixada para impedir a mutação.
3. Retire a amostra no laboratório. O Paciente Zero tentará cortar seu caminho. Se você ficar parado à vista dele, ele pode contornar sua posição pelo lado menos vigiado. Mude de posição para forçá-lo a corrigir a rota. Quando ele recuar, mantenha-o à vista ou acerte-o para interromper a regeneração. O peito luminoso fica vulnerável durante o golpe. Você pode escapar com ele vivo.
4. Atravesse a mata pelo cemitério ou use o caminhão da garagem na estrada leste. **F1** reúne a equipe para embarcar. Desvie pelo acostamento se o chefe derrubar uma árvore. As caixas médicas verdes na clínica, no gerador e no heliponto tratam infecção. Cada caixa vale uma vez. A 100% de infecção, um aliado se transforma ou, se for você, a missão termina em derrota.
5. Chame o resgate pelo rádio e sobreviva por dois minutos. Use **E** para assumir ou deixar a metralhadora e o botão esquerdo para disparar. Se preparou o farol, use o rádio outra vez para atrair parte da horda por 30 segundos. Assim que o helicóptero pousar, segure **E** no centro da pista.

No voo de volta, a Central pede uma confirmação pelo rádio. A cena muda conforme a infecção de quem embarcou. Se quiser sair da ilha sem sintomas, confira o estado da equipe antes de usar a última caixa médica. Ela trata todos os aliados e reduz sua infecção em 60 pontos.

Durante a decolagem, use o **botão direito** para mirar ou o **esquerdo** para atirar pela porta nos infectados. A transmissão continua. Use **V** para voltar à cena ou trocar de câmera, **Esc** para pausar ou **Espaço** para pular a cena. O relógio para no embarque.

#### Como despistar o Paciente Zero

Quando perde você de vista, o chefe verifica o último lugar onde viu você e tenta prever a rota até o heliponto. Corridas, disparos, explosões e o motor do caminhão podem denunciar sua posição. Ao chamar o resgate, o rádio também revela o destino.

No cemitério, use o muro como cobertura. Suspenda o fogo dos aliados com **F5**, selecione a pistola silenciada com **2** e atire no **sino**. O som atrai os infectados num raio de 52 m por 8 segundos. Os Brutamontes e os que já seguem a sirene ignoram o toque.

O Paciente Zero só cai nesse truque uma vez por tentativa. Se ele enxergar você ou ouvir o tiro, continua atrás de você. Quando o painel indicar **Indo ao sino**, passe pelas costas dele sem correr e mantenha pelo menos 7 m de distância. Ao chegar, ele olha em volta. O sino pode ser usado de novo após 20 segundos para desviar a horda.

## Missões da versão 1.0

| # | Local | Missão | Destaque |
|---|---|---|---|
| 0 | Porta-aviões | Treino | Tiro e veículos |
| 1 | Deserto | Invadir um acampamento | Infantaria |
| 2 | Cidade | Resgatar reféns | Combate urbano |
| 3 | Planície | Romper a linha inimiga | Tanque |
| 4 | Selva | Destruir radares e extrair a equipe | Helicóptero |
| 5 | Mar | Defender o porta-aviões | Caça |
| 6 | Montanha | Atacar o quartel-general | Tudo combinado |

### Novas operações

Operação Sombra, Cidade Sitiada e Operação Zona Morta já estão no menu. A numeração das missões anteriores foi mantida para preservar as partidas salvas.

| Operação | Objetivo |
|---|---|
| Operação Sombra | Infiltrar-se à noite com o visor e recuperar dados de dois terminais |
| Cidade Sitiada | Resgatar reféns em prédios, ruas e vielas |
| Operação Zona Morta | Recuperar uma amostra e escapar do Paciente Zero na Ilha do Farol |
| Carga Mortal | Interceptar um trem militar em movimento |
| Tempestade Branca | Invadir uma base nas montanhas durante uma nevasca |
| Águas Hostis | Usar uma lancha para abordar um navio inimigo |
| Queda Livre | Saltar de paraquedas e escolher onde pousar |
| Última Resistência | Defender uma base contra ondas de inimigos |
| Linha de Fogo | Combinar infantaria, tanque e apoio aéreo na missão final |

## Etapas

Regra: só avançamos quando a etapa atual estiver divertida.

### 1. Protótipo (feito, falta avaliar)

- [x] Andar, correr, pular e agachar
- [x] Fuzil com mira, recuo e recarga
- [x] Inimigos que patrulham, investigam barulhos e combatem
- [x] Mapa de teste no deserto
- [x] Vida, munição, vitória, derrota e menus
- [ ] Jogar e ajustar tiro, dificuldade e inimigos

### 2. Missão do deserto completa (feito, falta avaliar)

- [x] Objetivos variados: sabotar o rádio e pegar documentos
- [x] Fuga até um ponto de extração, com reforços e helicóptero
- [x] Granadas
- [x] Segunda arma: pistola silenciada
- [x] Tipos de inimigo: atirador de elite, blindado pesado e oficial
- [ ] Jogar e ajustar ritmo, reforços e furtividade

### 3. Veículos

- [x] Tanque: direção, torre, canhão, metralhadora e blindados inimigos
- [ ] Jogar e ajustar o tanque
- [x] Helicóptero: voo, metralhadora, foguetes, iscas, defesa antiaérea e piloto inimigo
- [ ] Jogar e ajustar o helicóptero
- [x] Caça: decolagem e pouso no porta-aviões, canhão, mísseis guiados e pilotos inimigos
- [ ] Jogar e ajustar o caça

### 4. Porta-aviões e treino

- [x] Modelo do porta-aviões, com convés por onde andar (feito junto com o caça)
- [x] Escolha da arma principal nas instruções da missão
- [x] Base por onde se anda, com arsenal, hangar, sala de operações e alojamento
- [x] Personalização das armas, medalhas e estatísticas
- [x] Treino de tiro com alvos móveis e desafio
- [x] Convés com tripulação, caças e helicópteros em atividade
- [x] Treino de veículos, com exercícios, treino livre e provas cronometradas
- [ ] Jogar e ajustar os tempos das provas de veículos
- [ ] Jogar e ajustar a base, as peças das armas e as metas das medalhas

### 5. Demais missões

- [ ] Planície (primeira versão feita junto com o tanque)
- [ ] Selva (primeira versão feita junto com o helicóptero)
- [ ] Mar (primeira versão feita junto com o caça)
- [x] Cidade Sitiada, combate urbano e resgate de reféns
- [ ] Montanha
- [x] Operação Sombra, primeira versão
- [ ] Avaliar as rotas de infiltração e a dificuldade após o alarme
- [x] Progressão: patentes, dinheiro, estrelas, segredos, dossiês e dificuldades
- [x] Esquadrão permanente com escalação e evolução individual no Deserto, na Planície e na Cidade
- [x] Equipamento por soldado com escolha na mesa e consulta no alojamento
- [ ] Jogar e ajustar preços, tempos das estrelas e dificuldades
- [ ] História

### 6. Finalização

- [ ] Sons definitivos (os atuais são gerados por código)
- [x] Otimizar o desenho dos cenários, a montagem dos mapas e os efeitos de combate
- [ ] Gerar um `.exe` que dispense o Godot
- [ ] Publicação

## Para quem for mexer no projeto

Abra `project.godot` no editor do Godot 4.8. O mapa, os personagens e a interface são montados por código, então a cena principal aparece quase vazia no editor.

| Arquivo | Função |
|---|---|
| `scripts/main.gd` | Monta a partida, cuida dos menus e do resultado |
| `scripts/mission_list.gd` | Lista de missões e textos dos menus |
| `scripts/mission.gd` | Base das missões |
| `scripts/base_mission.gd` e `base_world.gd` | A vida na base: o que se usa em cada sala, e o mar em volta |
| `scripts/island_base.gd` | Praça, instalações, transporte e pessoal da ilha |
| `scripts/operation_plan.gd` e `operation_panel.gd` | Escolhas do jogador e tela de preparação |
| `scripts/mission_trip.gd` e `trip_overlay.gd` | Transporte em 3D, câmeras e mapa do trajeto |
| `scripts/transport_flight.gd` | Pilotagem assistida na partida da ilha e no pouso no Deserto |
| `scripts/base_carrier.gd`, `base_interior.gd`, `hangar.gd` e `deck_lift.gd` | Convés com aberturas, salas, veículos em exposição e elevador |
| `scripts/deck_traffic.gd`, `deck_jet.gd` e `crew.gd` | Movimento do convés: helicópteros, caças e tripulação |
| `scripts/training_range.gd` e `practice_target.gd` | Desafio do treino e alvos |
| `scripts/vehicle_training.gd` e `training_panel.gd` | Treinamento de veículos: exercícios, provas e a tela de escolha |
| `scripts/training_field.gd` | Campo de instrução: relevo, pista do tanque, helipontos e obstáculos |
| `scripts/training_ring.gd`, `training_target.gd` e `training_drone.gd` | Portais e argolas, alvos de madeira e alvos voadores |
| `scripts/base_panels.gd` e `ops_map.gd` | Bancada, loja, fichas, carreira e mapa das missões |
| `scripts/gun_mods.gd` | Peças das armas e o efeito de cada uma |
| `scripts/progress.gd` | Campanha gravada: experiência, dinheiro, compras, estrelas, medalhas e recordes |
| `scripts/roster.gd` | Identidades, equipamentos, experiência, níveis e histórico dos seis soldados |
| `scripts/career.gd` | Patentes, dificuldades, preços e recompensas |
| `scripts/secrets.gd` e `dossier.gd` | Regras das estrelas, objetivos secretos e dossiês de cada missão |
| `scripts/star_row.gd` | Desenho das estrelas |
| `scripts/desert_mission.gd`, `plains_mission.gd`, `jungle_mission.gd`, `sea_mission.gd` e `shadow_mission.gd` | Objetivos de cada missão |
| `scripts/city_world.gd`, `city_mission.gd` e `hostage.gd` | Quarteirões, patrulhas, libertação, escolta e embarque dos civis |
| `scripts/night.gd` | Perfis noturnos, luzes locais, balizas e partículas |
| `scripts/night_sky.gdshader`, `weather.gdshader` e `night_vision.gdshader` | Céu, chuva e areia, e filtro de visão noturna |
| `scripts/world.gd` | Base dos mapas: céu, terreno, navegação e construções |
| `scripts/desert_world.gd`, `plains_world.gd`, `jungle_world.gd`, `sea_world.gd` e `shadow_world.gd` | Cada mapa e a posição dos inimigos |
| `scripts/jungle_river.gd` e `jungle_water.gdshader` | Relevo do rio, ponte, cachoeira e ondas geradas pelos rotores |
| `scripts/player.gd` | Movimento, câmera, vida, passagem de balas, supressão e uso dos veículos |
| `scripts/suppression.gdshader` | Escurecimento periférico e indicação do lado da passagem, atrás da interface |
| `scripts/weapon.gd` | Tiro, recarga, troca de arma e arremesso de granada |
| `scripts/gun.gd` | Lista, características e modelo de cada arma |
| `scripts/gun_hand.gd` | Luvas, dedos e mangas em primeira pessoa |
| `scripts/gun_motion.gd` | Poses das mãos e peças móveis nos ciclos de cada arma |
| `scripts/grenade.gd` e `blast.gd` | Granada e dano de explosão |
| `scripts/interactable.gd` | O que se usa com a tecla E |
| `scripts/airframe.gd` | Modelo de helicóptero, comum a todos |
| `scripts/helicopter.gd` | Helicóptero de resgate do deserto |
| `scripts/armor.gd` | Base de veículos, canhões e construções: torre, tiro e dano |
| `scripts/vehicle.gd` | Base do que se dirige: entrada, metralhadora, reparo e visão |
| `scripts/crewed_gun.gd` | Guarnição de dois soldados dos canhões antitanque e antiaéreos |
| `scripts/tank.gd`, `at_gun.gd` e `bunker.gd` | Tanque, canhão antitanque e posto de comando |
| `scripts/aircraft.gd` | Base do que voa: aviso de mísseis, iscas e queda |
| `scripts/chopper.gd` | Helicóptero de combate: voo e foguetes |
| `scripts/jet.gd` | Caça e bombardeiro: voo, mísseis, decolagem e pouso |
| `scripts/plane_body.gd` | Modelos de avião |
| `scripts/carrier.gd` e `ship.gd` | Porta-aviões e navio inimigo |
| `scripts/radar.gd`, `sam.gd` e `flak.gd` | Radar, lançador de mísseis e canhão antiaéreo |
| `scripts/missile.gd` | Míssil guiado |
| `scripts/armor_ai.gd` | Comportamento dos blindados e canhões inimigos |
| `scripts/sam_ai.gd`, `chopper_ai.gd` e `jet_ai.gd` | Operador dos mísseis e pilotos inimigos |
| `scripts/shell.gd` | Projéteis de canhão, foguetes e balas antiaéreas |
| `scripts/crushable.gd` | O que o tanque derruba |
| `scripts/enemy.gd` | Comportamento dos inimigos |
| `scripts/infantry_tactics.gd` | Cerco, emboscada, recuo, apoio local e uso de granadas |
| `scripts/ally.gd` | Movimento e modelo dos aliados e comportamento da equipe de resgate |
| `scripts/squad.gd` e `scripts/squad_member.gd` | Formação, ordens, combate, cura e baixas |
| `scripts/squad_radio.gd` e `audio/radio` | Falas do esquadrão geradas com Kokoro em português brasileiro, com filtro de rádio |
| `scripts/quarantine_flight.gd` e `audio/radio/zm_*.ogg` | Voo de resgate da Zona Morta, com mensagens por escrito e efeitos de rádio e tosse gerados com Sound e editados com FFmpeg |
| `scripts/soldier_body.gd` | Modelo de soldado, comum a inimigos e aliados |
| `scripts/hit_reaction.gd` | Reações a impactos e quedas dos soldados e infectados |
| `scripts/hud.gd` | Interface e menus |
| `scripts/game.gd` | Preferências e estado que passa de uma missão para outra |
| `scripts/settings.gd` | Teclas, qualidade gráfica, campo de visão e volumes, com os valores padrão |
| `scripts/options_panel.gd` | Menu de opções |
| `scripts/kit.gd` | Peças low poly usadas no cenário |
| `scripts/fx.gd` | Marcas de tiro, cápsulas, destroços, poeira, explosões e fumaça |
| `scripts/wall_section.gd` | Destruição de paredes e rotas de infantaria pelas brechas |
| `scripts/foliage.gdshader` | Movimento da vegetação sob os rotores |
| `scripts/sfx.gd` | Síntese dos efeitos, variações de disparos, reverberação e controle de picos |
| `scripts/voices.gd` e `audio/voices` | Falas dos inimigos: frases, prioridade e gravações |

Os preços, as recompensas e o que muda em cada dificuldade (`LEVELS`) estão em `scripts/career.gd`. O tempo da segunda estrela (`par`), os segredos e a posição dos dossiês estão em `scripts/secrets.gd`.

O plano guarda um identificador por vaga. A lista de funções para a viagem vem das vagas ocupadas. Ao encerrar uma tentativa, `main.gd` registra o estado dos membros, inclusive os que estão em veículos. `Progress.record_mission()` atualiza as fichas na mesma gravação da carreira. Saves sem a seção `[esquadrao]` começam com os seis soldados no nível 1, sem alterar as conquistas antigas. Mantenha as chaves de `Roster.NAMES` estáveis ao mudar um nome. Ajuste os limites de XP em `roster.gd` e os efeitos em `squad_member.gd`.

O rascunho guarda uma cópia da carga por identificador. `Progress.equip_squad()` grava as escolhas na seção `[carga_esquadrao]`. Um item ausente ou incompatível com a função faz só aquele soldado voltar à carga leve. O uso do curativo pertence à tentativa e fica fora do save. Os modelos de transporte e combate usam `SoldierBody.equip_squad()`.

Para mudar o equilíbrio de todas as dificuldades, ajuste no início de `scripts/enemy.gd`: `DAMAGE` (dano por tiro) e `SPREAD` (quanto maior, pior a mira). Logo abaixo ficam os números de cada tipo, como `SNIPER_DAMAGE`, `AIM_TIME` (tempo do laser), `HEAVY_HEALTH`, `CALL_TIME` (duração da chamada) e `CALLS`. O tipo de cada inimigo do mapa é o `kind` em `_define_enemies`. O tamanho dos reforços está nas chamadas de `_send_wave` em `scripts/desert_mission.gd`.

O tempo até o grito (`SHOUT_DELAY`) e o alcance dele (`SHOUT_RANGE`) também ficam no início de `scripts/enemy.gd`.

Os títulos usam a fonte Black Ops One, com a licença livre OFL em `fonts/OFL.txt`. Os sons dos botões são gerados em `scripts/sfx.gd` e valem para qualquer botão novo.

As vozes foram geradas por computador, com o Chatterbox (licença MIT) sobre um timbre sintético do Kokoro (licença Apache). Para trocar uma fala, substitua o `.ogg` de mesmo nome em `audio/voices`, ajuste a legenda em `LINES`, no início de `scripts/voices.gd`, e abra o projeto uma vez no editor para importar o arquivo. A frase número 1 de cada situação é o arquivo que termina em `_1`.

Na planície, ajuste em `scripts/armor_ai.gd` o `VOLLEY_GAP` (intervalo entre tiros inimigos) e o `error_rate` (quanto maior, pior a mira). A vida e o dano dos tanques estão em `scripts/plains_mission.gd`.

Na selva, o dano das balas antiaéreas (`shell_damage`) está em `scripts/flak.gd`, o dos mísseis em `scripts/sam.gd`, e a vida dos helicópteros em `scripts/jungle_mission.gd`. A mira dos antiaéreos fica em `_build_defences`, no mesmo arquivo.

No mar, o tamanho das ondas (`WAVES`) e a vida e o dano dos aviões e do navio estão em `scripts/sea_mission.gd`. A vida do porta-aviões está em `scripts/carrier.gd`, e a pontaria dos pilotos (`error_rate`), em `scripts/jet_ai.gd`.

Na base, o efeito das peças está em `scripts/gun_mods.gd`, as metas das medalhas em `MEDALS`, no início de `scripts/progress.gd`, e a duração do desafio (`TIME`) em `scripts/training_range.gd`. Os tempos das provas de veículos estão em `TRIALS`, em `scripts/career.gd`, os exercícios e as penalidades no início de `scripts/vehicle_training.gd`, e o traçado da pista e das argolas no início de `scripts/training_field.gd`. A base é a missão de índice -1 (`Game.BASE`) e não aparece em `MissionList.ALL`. O histórico fica em `user://progresso.cfg`: apague esse arquivo e a cópia `progresso.cfg.bak` para recomeçar a carreira. Ao criar uma missão, acrescente o lugar dela em `PLACES`, em `scripts/ops_map.gd`, e as estrelas, os segredos e os dossiês em `scripts/secrets.gd`.

### Teclas e sons novos

Para criar uma ação, acrescente-a em `ACTIONS`, em `scripts/settings.gd`; ela aparece sozinha no menu. O campo `where` diz onde ela vale, e só há conflito de tecla entre ações do mesmo lugar. Em textos para o jogador, escreva `{interact}` no lugar da tecla e passe o texto por `Settings.hint()`. Todo som novo precisa do canal `Settings.EFFECTS` ou `Settings.SPEECH`, senão só o volume geral o controla.

### Ajustes da noite

`Game.night` guarda o período da partida sem alterar os índices das missões ou o arquivo de preferências. Cada entrada de `MissionList.ALL` aponta para um perfil em `scripts/night.gd`. Ajuste `density` para a névoa e `sight` para o alcance visual da infantaria contra o jogador a pé, inclusive para os reforços.

O dia conserva o ambiente de cada mapa. À noite, a Lua reaproveita a luz direcional. As luzes locais adicionais não projetam sombras. Chuva e areia usam um único MultiMesh por mapa, com posições recicladas na GPU ao redor da câmera. O filtro do visor só é desenhado quando ligado, antes da interface.

### Desempenho

Para comparar versões na mesma máquina, feche outras instâncias do jogo e rode o teste com vídeo. No PowerShell, use o executável de console do Godot 4.8.

```powershell
Godot_v4.8-stable_win64_console.exe --windowed --resolution 1600x900 --disable-vsync --audio-driver Dummy --fixed-fps 60 --path . res://tests/performance.tscn -- --test
```

O teste percorre a base e as sete missões em qualidade Alta. Mede a carga até a partida ficar pronta, espera 60 quadros e cronometra os 180 seguintes na posição inicial. A coluna `p95` mostra o tempo que 95% dos quadros não ultrapassaram. As contagens de nós, chamadas de desenho e primitivas são do fim da amostra.

O passo fixo mantém a simulação em 1/60 s por quadro. Os tempos da tabela vêm do relógio real e variam com a carga da máquina. Repita o teste para comparar os resultados. A amostra cobre o início da partida e deixa de fora os picos de combate. Com `--headless`, os contadores de desenho ficam zerados.

As malhas de `Kit` são compartilhadas até a saída do mapa. Para variar uma peça, ajuste a escala ou o `material_override` da instância. Alterar a malha diretamente afeta todas as peças que a utilizam.

### Testes

No Git Bash, dentro da pasta do projeto:

```
GODOT=/caminho/do/Godot_console.exe tests/run.sh
```

Os testes rodam sem abrir janela e gravam os registros em `tests/out`.

A suíte inclui as missões, o esquadrão e os veículos nos dois períodos. Use `--part=squad` para testar as ordens, os áudios, a cura e o combate no Deserto e na Planície. Para repetir só a missão da selva à noite, use `godot --headless --fixed-fps 60 --path . res://tests/smoke.tscn -- --test --part=jungle --night`.

Para verificar a ilha, a ligação com o navio, o planejamento, a pilotagem, os três veículos da rota sul e o retorno, use `godot --headless --fixed-fps 60 --path . res://tests/deployment.tscn -- --test`.

No PowerShell, rode os testes do esquadrão com `--test` para manter o progresso real intacto. A parte `roster` verifica gravações antigas, backup, evolução, equipamentos e cliques na mesa. Sem `--headless`, ela salva as imagens `efetivo_*.png` em `tests/out`. O teste de embarque também cobre a troca de soldados, o cancelamento do rascunho, a equipe parcial, a partida solo, a extração, a reposição do curativo no reinício e o pagamento único por resultado.

```powershell
Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . --quit-after 15000 res://tests/smoke.tscn -- --test --part=roster
Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . --quit-after 15000 res://tests/deployment.tscn -- --test
```

Na Selva, `--part=jungle` verifica as rotas de aproximação e o resgate. Use `--part=boat` para testar a passagem sob a ponte. Com vídeo, `--part=jungle_views` salva as vistas dos postos, do rio e das duas áreas de pouso. Acrescente `--night` para conferir a iluminação na chuva.

Use `--part=handling` para verificar a direção dos veículos de rodas, as munições e a fumaça do tanque.

Use `--part=effects` para verificar a ejeção, a marca de tiro, a explosão, a passagem pela brecha e a acústica da casa. Com vídeo, esse teste salva as imagens `fx_*.png` em `tests/out`. O teste `--part=chopper` confere o efeito do rotor na vegetação e na água e testa a subida automática sobre a ponte e a cachoeira.

Use `--part=impact` para testar as variações de disparo, o lado do assobio, a cobertura, a estabilidade da mira, o fim da supressão, as reações a acertos e o fogo de veículos. Acrescente `--night` para conferir a supressão com o visor ligado. Com vídeo, o teste salva `impacto_*.png` em `tests/out`.

Use `--part=base` para percorrer as salas a pé e conferir a bancada, o treino, o mapa, as fichas, o elevador e o convés. Com vídeo, `--part=base_views` fotografa cada lugar e cada tela, e `--view=` limita a um grupo (`salas`, `movimento` ou `telas`) ou a uma sala, como `--view=hangar`.

Para o treinamento de veículos, use `res://tests/training.tscn` com `--part=menu`, `tank`, `heli` ou `jet`. Um robô faz cada prova só com as teclas e mostra o tempo de cada etapa, o que ajuda a ajustar as medalhas. Com vídeo, `--part=views` fotografa o campo, a tela e cada exercício.

```powershell
Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . --quit-after 40000 res://tests/training.tscn -- --test --part=tank
```

Use `--part=career` para conferir recompensas, compras, gravação e menus, `--part=secrets` para os objetivos secretos e `--part=dossiers` para chegar a cada dossiê. Com vídeo, `--part=career_views` fotografa as telas da carreira.

Use `--part=title_views`, com vídeo, para refazer as imagens dos cartões de missão, em `images/missions`, e fotografar a tela inicial. Depois, rode `godot --headless --path . --import`.

Use `--part=options` para conferir a troca de teclas, a gravação, o vídeo e os canais de som. Com vídeo, `--part=options_views` fotografa o menu e mede cada qualidade gráfica.

Use `--part=shadow` para conferir o visor, a cópia dos dados e a extração com e sem alarme. O campo `night_only` em `MissionList.ALL` ativa a noite mesmo sem a opção `--night`.

Use `--part=city` para testar a Cidade de dia e acrescente `--night` para repetir à noite. O teste cobre a escolta, o embarque parcial e completo, a perda de um civil, a atuação do esquadrão e o combate na avenida.

Use `--part=quarantine` para testar a operação noturna, o grito e as mutações, a perseguição, o flanco e o recuo do Paciente Zero, o sino, a sirene, o caminhão, a metralhadora, as ondas e a extração. O teste adianta o relógio entre ondas. Também verifica o voo com um aliado infectado, a equipe tratada e o jogador sozinho, além da pausa e dos atalhos de câmera e de pular a cena. Com vídeo, `--part=title_views --only-quarantine` refaz apenas o cartão da Zona Morta.

Para conferir no Godot os onze ambientes, o visor e as câmeras dos veículos, rode o teste abaixo com vídeo. A opção `--profile-weather` também registra a mediana do tempo de 60 quadros por condição na posição de teste. É uma amostra local, sem combate.

```
godot --disable-vsync --fixed-fps 60 --path . res://tests/smoke.tscn -- --test --part=weather --profile-weather
```

Para conferir as poses no Godot, rode a parte `hands` com vídeo habilitado. Ela salva em `tests/out` as imagens de empunhadura, mira, disparo, recarga e arremesso.

```
godot --path . --fixed-fps 60 res://tests/smoke.tscn -- --test --part=hands
```

Para medir a dificuldade, um robô joga a missão inteira várias vezes. Os números são o total de partidas e o erro de mira. No deserto, 0.022 é um jogador médio e 0.04 um ruim; no tanque, 0.012 e 0.025; no helicóptero e no caça, 0.015 e 0.03:

```
GODOT=/caminho/do/Godot_console.exe tests/bot.sh 12 0.022
GODOT=/caminho/do/Godot_console.exe tests/bot.sh 7 0.012 tank_bot
GODOT=/caminho/do/Godot_console.exe tests/bot.sh 7 0.015 chopper_bot
GODOT=/caminho/do/Godot_console.exe tests/bot.sh 7 0.015 jet_bot
```

Depois do robô vêm a arma do deserto, na ordem do menu (0 é o fuzil, 4 é o lança-foguete), e a dificuldade (0 é Recruta, 3 é Elite; sem o número, vale Soldado):

```
GODOT=/caminho/do/Godot_console.exe tests/bot.sh 12 0.022 bot 1
GODOT=/caminho/do/Godot_console.exe tests/bot.sh 7 0.015 chopper_bot 0 3
```
