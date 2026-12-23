defmodule CodenamesWeb.BoardLive do
  use CodenamesWeb, :live_view

  alias Codenames.{Game, Games}
  alias CodenamesWeb.Christmas

  @impl true
  def mount(%{"code" => code}, _session, socket) do
    code = String.upcase(code)

    if Games.exists?(code) do
      if connected?(socket),
        do: Phoenix.PubSub.subscribe(Codenames.PubSub, Game.topic(code))

      {:ok,
       socket
       |> assign(code: code, page_title: "Board · " <> code)
       # Joining an already-finished game skips the ceremony and lands
       # straight on the debrief board.
       |> assign(ceremony: false, ceremony_ref: nil)
       |> assign_game(Games.state(code))}
    else
      {:ok,
       socket
       |> put_flash(:error, "No game found with code #{code}")
       |> push_navigate(to: ~p"/")}
    end
  end

  @impl true
  def handle_event("reveal", %{"index" => index}, socket) do
    Games.reveal(socket.assigns.code, String.to_integer(index))
    {:noreply, socket}
  end

  def handle_event("end_turn", _params, socket) do
    Games.end_turn(socket.assigns.code)
    {:noreply, socket}
  end

  def handle_event("restart", _params, socket) do
    Games.restart(socket.assigns.code)
    {:noreply, socket}
  end

  def handle_event("skip_ceremony", _params, socket) do
    {:noreply, assign(socket, ceremony: false, ceremony_ref: nil)}
  end

  @impl true
  def handle_info({:game_updated, state, meta}, socket) do
    {:noreply,
     socket
     |> assign_ceremony(meta)
     |> assign_game(state)
     |> push_meta_event(meta)
     |> push_tension(state)}
  end

  def handle_info({:end_ceremony, ref}, %{assigns: %{ceremony_ref: ref}} = socket),
    do: {:noreply, assign(socket, ceremony: false, ceremony_ref: nil)}

  # Stale timer from a ceremony that was skipped or superseded by a restart.
  def handle_info({:end_ceremony, _ref}, socket), do: {:noreply, socket}

  # The winning reveal kicks off the ceremony: the full-screen winner overlay
  # plays while the fanfare runs, then gives way to the calm debrief board.
  # Timings track the win audio in assets/js/audio.js — the overlay fades out
  # right after the final chord lands.
  defp assign_ceremony(socket, %{event: :reveal, winner: winner} = meta)
       when not is_nil(winner) do
    ref = make_ref()
    duration = if meta.winning_reason == :assassin, do: 11_500, else: 9_000
    Process.send_after(self(), {:end_ceremony, ref}, duration)
    assign(socket, ceremony: true, ceremony_ref: ref)
  end

  defp assign_ceremony(socket, %{event: :restart}),
    do: assign(socket, ceremony: false, ceremony_ref: nil)

  defp assign_ceremony(socket, _meta), do: socket

  defp push_tension(socket, state) do
    push_event(socket, "tension_check", %{
      red: Game.remaining(state, :red),
      blue: Game.remaining(state, :blue),
      current_turn: to_string(state.current_turn),
      winner: state.winner && to_string(state.winner)
    })
  end

  defp push_meta_event(socket, %{event: :reveal} = meta) do
    push_event(socket, "card_revealed", %{
      index: meta.index,
      kind: to_string(meta.kind),
      guessing_team: to_string(meta.guessing_team),
      winner: meta.winner && to_string(meta.winner),
      winning_reason: meta.winning_reason && to_string(meta.winning_reason)
    })
  end

  defp push_meta_event(socket, %{event: :end_turn, current_turn: turn}),
    do: push_event(socket, "turn_ended", %{current_turn: to_string(turn)})

  defp push_meta_event(socket, %{event: :restart}),
    do: push_event(socket, "game_restarted", %{})

  defp push_meta_event(socket, _), do: socket

  defp assign_game(socket, game) do
    cards =
      [game.words, game.assignments, game.revealed]
      |> Enum.zip()
      |> Enum.with_index()
      |> Enum.map(fn {{word, kind, revealed}, i} ->
        %{index: i, word: word, kind: kind, revealed: revealed}
      end)

    assign(socket, game: game, cards: cards)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.flash_group flash={@flash} />

    <div class={[
      "relative h-dvh w-screen overflow-hidden bg-stone-100 dark:bg-stone-900 xmas:bg-transparent flex flex-col p-3 sm:p-4 lg:p-6 gap-3 sm:gap-4 lg:gap-5",
      "ring-[10px] ring-inset xmas:ring-0 transition-[box-shadow] duration-300",
      !@game.winner && @game.current_turn == :red && "ring-red-700 cursor-red",
      !@game.winner && @game.current_turn == :blue && "ring-blue-800 cursor-blue",
      @game.winner == :red && "ring-red-700/35",
      @game.winner == :blue && "ring-blue-800/35"
    ]}>
      <div class={[
        "candy-frame hidden xmas:block",
        candy_class(@game.winner || @game.current_turn),
        @game.winner && "opacity-60"
      ]}>
      </div>
      <div class="flex items-center justify-between gap-3 shrink-0">
        <div class="flex items-center gap-3 sm:gap-5">
          <div class="leading-none">
            <div class="text-[10px] sm:text-xs font-medium uppercase tracking-[0.25em] text-stone-400 dark:text-stone-500 xmas:text-base-content/75 mb-1">
              room code
            </div>
            <div class="text-2xl sm:text-3xl lg:text-4xl font-black tracking-[0.3em] text-stone-700 dark:text-stone-300 xmas:text-base-content">
              {@code}
            </div>
          </div>
          <div
            :if={!@game.winner}
            class={[
              "text-2xl sm:text-3xl lg:text-5xl font-black px-5 sm:px-7 lg:px-9 py-1.5 sm:py-2 lg:py-3 rounded-full uppercase tracking-wider shadow-lg",
              team_pill_class(@game.current_turn)
            ]}
          >
            {to_string(@game.current_turn)} team
          </div>
          <div
            :if={debrief?(@game, @ceremony)}
            id="debrief-winner"
            class={[
              "debrief-pill flex items-center gap-2 sm:gap-3 text-xl sm:text-3xl lg:text-5xl font-black px-5 sm:px-7 lg:px-9 py-1.5 sm:py-2 lg:py-3 rounded-full uppercase tracking-wider shadow-lg",
              team_pill_class(@game.winner)
            ]}
          >
            <.icon name="hero-trophy" class="size-6 sm:size-8 lg:size-11" />
            {to_string(@game.winner)} won
          </div>
        </div>

        <div class="flex items-center gap-3 sm:gap-5 xmas:max-sm:gap-0.5 text-3xl sm:text-5xl lg:text-7xl font-black tabular-nums">
          <div class={["ornament ornament-red text-red-700", turn?(@game, :red) && "ornament-active"]}>
            {Game.remaining(@game, :red)}
          </div>
          <div class="text-stone-400 text-xl sm:text-3xl xmas:hidden">·</div>
          <div class={[
            "ornament ornament-blue text-blue-800",
            turn?(@game, :blue) && "ornament-active"
          ]}>
            {Game.remaining(@game, :blue)}
          </div>
        </div>

        <div class="flex gap-2">
          <button
            :if={!@game.winner}
            phx-click="end_turn"
            class="btn btn-outline btn-sm sm:btn-md lg:btn-lg"
          >
            End Turn
          </button>
          <button
            :if={debrief?(@game, @ceremony)}
            id="new-game"
            phx-click="restart"
            class="new-game-btn btn btn-neutral btn-sm sm:btn-md lg:btn-lg gap-2"
          >
            <.icon name="hero-arrow-path" class="new-game-icon size-4 sm:size-5 lg:size-6" /> New Game
          </button>
          <.link
            :if={!@game.winner}
            navigate={~p"/spymaster/#{@code}"}
            data-confirm="Are you the spymaster? Don't peek if not!"
            class="btn btn-secondary btn-sm sm:btn-md lg:btn-lg"
          >
            Spymaster
          </.link>
        </div>
      </div>

      <div
        id="board"
        class={[
          "flex-1 min-h-0 grid grid-cols-5 grid-rows-5 gap-2 sm:gap-3 lg:gap-4",
          debrief?(@game, @ceremony) && "is-debrief"
        ]}
      >
        <button
          :for={card <- @cards}
          id={"card-#{card.index}"}
          phx-click="reveal"
          phx-value-index={card.index}
          disabled={card.revealed || @game.winner != nil}
          style={"--card-i: #{card.index}; --sway-i: #{rem(card.index * 7, 25)}"}
          class={[
            "card relative rounded-xl select-none",
            !card.revealed && !@game.winner &&
              "hover:scale-[1.02] active:scale-95 transition-transform duration-150 cursor-pointer",
            (card.revealed || @game.winner) && "cursor-default"
          ]}
        >
          <div class={[
            "card-inner absolute inset-0 rounded-xl",
            (card.revealed || debrief?(@game, @ceremony)) && "is-flipped",
            !card.revealed && "is-unguessed"
          ]}>
            <div class={[
              "card-face card-front rounded-xl",
              "bg-amber-50 text-stone-800 shadow-md font-black uppercase",
              "tracking-tight leading-none p-1",
              word_text_class(card.word)
            ]}>
              <span class="text-balance">{card.word}</span>
            </div>
            <div class={[
              "card-face card-back rounded-xl shadow-inner font-black uppercase",
              "tracking-tight leading-none p-1",
              word_text_class(card.word),
              card_color(card.kind),
              !card.revealed && "unguessed-mark"
            ]}>
              <span class="text-balance">{card.word}</span>
            </div>
          </div>
        </button>
      </div>
    </div>

    <div
      :if={@ceremony && @game.winning_reason == :assassin}
      class="assassin-reveal-overlay fixed inset-0 z-40 flex items-center justify-center bg-black/95 backdrop-blur-md p-6"
    >
      <div class="text-center space-y-6 sm:space-y-8">
        <div class="assassin-shake assassin-text-pulse text-6xl sm:text-8xl lg:text-[11rem] leading-none font-black uppercase text-red-600 tracking-[0.15em]">
          Assassin
        </div>
        <div class="text-3xl sm:text-5xl lg:text-7xl font-bold text-stone-100 tracking-wide">
          {assassin_word(@game)}
        </div>
        <div class={[
          "text-2xl sm:text-4xl lg:text-5xl font-black uppercase tracking-wider",
          losing_team_class(@game.winner)
        ]}>
          {opposing_team(@game.winner)} picked it
        </div>
      </div>
    </div>

    <div
      :if={@ceremony && @game.winner}
      id="winner-overlay"
      phx-click="skip_ceremony"
      phx-remove={JS.hide(transition: {"winner-overlay-exit", "", ""}, time: 900)}
      class={[
        "winner-overlay fixed inset-0 z-50 flex items-center justify-center backdrop-blur-sm p-6 cursor-pointer",
        @game.winner == :red && "bg-red-900/75",
        @game.winner == :blue && "bg-blue-900/75",
        @game.winning_reason == :assassin && "winner-overlay-delayed"
      ]}
    >
      <Christmas.candy_cane_shower class={cane_color(@game.winner)} />
      <div class="winner-content relative text-center space-y-6">
        <div class="text-7xl sm:text-8xl lg:text-9xl font-black text-white drop-shadow-2xl uppercase tracking-tight">
          {to_string(@game.winner)} wins
        </div>
        <div class="winner-hint text-sm sm:text-base font-medium uppercase tracking-[0.3em] text-white/60">
          tap to review the board
        </div>
      </div>
    </div>
    """
  end

  # The resting state after a game: every card face-up for the post-game
  # "who meant what" conversation, until someone starts a new game.
  defp debrief?(game, ceremony), do: game.winner != nil and not ceremony

  defp word_text_class(word) do
    case String.length(word) do
      n when n <= 6 -> "text-[clamp(0.625rem,3.2vw,5rem)]"
      n when n <= 8 -> "text-[clamp(0.55rem,2.6vw,4rem)]"
      n when n <= 10 -> "text-[clamp(0.45rem,2.0vw,3rem)]"
      _ -> "text-[clamp(0.4rem,1.7vw,2.5rem)]"
    end
  end

  defp card_color(:red), do: "bg-red-700 text-red-50"
  defp card_color(:blue), do: "bg-blue-800 text-blue-50"
  defp card_color(:neutral), do: "bg-stone-300 text-stone-700"
  defp card_color(:assassin), do: "bg-zinc-900 text-zinc-200"

  defp team_pill_class(:red), do: "bg-red-700 text-white"
  defp team_pill_class(:blue), do: "bg-blue-800 text-white"

  defp turn?(game, team), do: game.winner == nil and game.current_turn == team

  defp candy_class(:red), do: "candy-red"
  defp candy_class(:blue), do: "candy-blue"

  defp cane_color(:red), do: "text-red-600"
  defp cane_color(:blue), do: "text-blue-600"

  defp opposing_team(:red), do: "blue"
  defp opposing_team(:blue), do: "red"

  defp losing_team_class(:red), do: "text-blue-400"
  defp losing_team_class(:blue), do: "text-red-400"

  defp assassin_word(game) do
    game.words
    |> Enum.zip(game.assignments)
    |> Enum.find_value(fn {w, a} -> a == :assassin && w end)
  end
end
