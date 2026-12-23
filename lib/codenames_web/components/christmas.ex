defmodule CodenamesWeb.Christmas do
  @moduledoc """
  Decorations for the Christmas theme. Styles live in `assets/css/christmas.css`.

  Everything here is hidden unless `<html data-theme="christmas">` is set in
  `root.html.heex`. Remove that attribute to put the decorations away.
  """
  use Phoenix.Component

  # Positions come from the index rather than :rand, so the scatter looks
  # random but every render of the page is identical.
  @flakes (for i <- 0..35 do
             duration = 11 + rem(i * 7, 13)

             %{
               crystal?: rem(i, 3) != 0,
               style:
                 Enum.join(
                   [
                     "left: #{rem(i * 41 + 7, 100)}%",
                     "--flake-size: #{Enum.at([5, 16, 24, 7, 20, 32, 6, 14, 27], rem(i, 9))}px",
                     "--fall: #{duration}s",
                     "--fall-delay: -#{rem(i * 17, 24)}s",
                     "--sway: #{rem(i * 11, 30) + 12}px",
                     "opacity: #{Enum.at([0.55, 0.9, 0.7, 0.8], rem(i, 4))}"
                   ],
                   "; "
                 )
             }
           end)

  @canes (for i <- 0..21 do
            %{
              style:
                Enum.join(
                  [
                    "left: #{rem(i * 37 + 3, 98)}%",
                    "--cane-size: #{Enum.at([56, 84, 68, 104], rem(i, 4))}px",
                    "--fall: #{Enum.at([3.4, 4.2, 3.8, 4.8, 3.1], rem(i, 5))}s",
                    "--fall-delay: #{rem(i * 7, 20) / 10}s",
                    "--spin: #{Enum.at([320, -280, 400, -360], rem(i, 4))}deg"
                  ],
                  "; "
                )
            }
          end)

  @doc "Snow falling behind the whole site. Lives in the root layout."
  def snowfall(assigns) do
    assigns = assign(assigns, :flakes, @flakes)

    ~H"""
    <div class="snowfall hidden xmas:block" aria-hidden="true">
      <svg width="0" height="0" class="absolute">
        <symbol id="snowflake" viewBox="-50 -50 100 100">
          <g fill="none" stroke="currentColor" stroke-width="7" stroke-linecap="round">
            <path
              :for={angle <- [0, 60, 120, 180, 240, 300]}
              transform={"rotate(#{angle})"}
              d="M0 0V-44M0 -18L-12 -29M0 -18L12 -29M0 -32L-8 -40M0 -32L8 -40"
            />
          </g>
        </symbol>
      </svg>
      <span :for={flake <- @flakes} class="flake" style={flake.style}>
        <svg :if={flake.crystal?} class="flake-shape"><use href="#snowflake" /></svg>
        <span :if={!flake.crystal?} class="flake-shape flake-dot"></span>
      </span>
    </div>
    """
  end

  @doc "A candy cane. The stripes take the current text color."
  attr :class, :any, default: nil
  attr :rest, :global

  def candy_cane(assigns) do
    ~H"""
    <svg class={@class} viewBox="0 0 64 120" fill="none" aria-hidden="true" {@rest}>
      <path
        d="M46 110V34a16 16 0 0 0-32 0v8"
        stroke="#0b261e"
        stroke-opacity=".35"
        stroke-width="20"
        stroke-linecap="round"
      />
      <path
        d="M46 110V34a16 16 0 0 0-32 0v8"
        stroke="#fffdf8"
        stroke-width="16"
        stroke-linecap="round"
      />
      <path
        d="M46 110V34a16 16 0 0 0-32 0v8"
        stroke="currentColor"
        stroke-width="16"
        stroke-dasharray="10 11"
      />
      <path
        d="M42 108V34a12 12 0 0 0-22-6"
        stroke="#fff"
        stroke-opacity=".45"
        stroke-width="3"
        stroke-linecap="round"
      />
    </svg>
    """
  end

  @doc "Candy canes tumbling down behind the winner announcement."
  attr :class, :any, default: nil

  def candy_cane_shower(assigns) do
    assigns = assign(assigns, :canes, @canes)

    ~H"""
    <div class={["cane-shower hidden xmas:block", @class]} aria-hidden="true">
      <.candy_cane :for={cane <- @canes} class="falling-cane" style={cane.style} />
    </div>
    """
  end

  @doc "Snowy front yard along the bottom of the home screen."
  def snowy_yard(assigns) do
    ~H"""
    <div class="snowy-yard hidden xmas:block" aria-hidden="true">
      <svg class="yard-hill" viewBox="0 0 1200 160" preserveAspectRatio="none">
        <path d="M0 70C180 10 360 20 560 62S960 110 1200 34V160H0Z" fill="#c9dde2" />
      </svg>
      <.pine class="yard-pine left-[4%] h-[92%]" />
      <.pine class="yard-pine hidden sm:block left-[13%] h-[62%]" />
      <.pine class="yard-pine right-[5%] h-[100%]" />
      <.pine class="yard-pine hidden sm:block right-[16%] h-[58%]" />
      <.candy_cane class="yard-cane left-[30%] sm:left-[24%] -rotate-6" />
      <.candy_cane class="yard-cane right-[33%] sm:right-[27%] rotate-6 -scale-x-100" />
      <svg class="yard-drift" viewBox="0 0 1200 100" preserveAspectRatio="none">
        <path d="M0 40C150 8 330 4 520 34S900 70 1200 18V100H0Z" fill="#fbfdfc" />
      </svg>
    </div>
    """
  end

  attr :class, :any, default: nil

  defp pine(assigns) do
    ~H"""
    <svg class={@class} viewBox="0 0 100 150">
      <path d="M44 120h12v30H44z" fill="#5b3a29" />
      <path d="M50 4L82 56H68L92 92H74L98 128H2L26 92H8L32 56H18Z" fill="#1d6b4d" />
      <path d="M50 4L66 30C60 27 56 34 50 30S40 27 34 30Z" fill="#fbfdfc" />
      <path
        d="M32 56L26 65C34 62 38 70 46 65S58 71 64 65 70 63 74 65L68 56C60 60 40 60 32 56Z"
        fill="#fbfdfc"
        opacity=".9"
      />
      <path
        d="M26 92L20 101C30 98 34 106 44 101S60 107 68 101 76 99 80 101L74 92C62 97 38 97 26 92Z"
        fill="#fbfdfc"
        opacity=".9"
      />
    </svg>
    """
  end
end
