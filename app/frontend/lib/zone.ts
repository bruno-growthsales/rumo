// Datas no fuso do Rumo (Brasília), o mesmo do servidor (config.time_zone). Com o relógio do
// navegador, depois das 21h (ou fora do Brasil) o dia virava o seguinte: a leitura ou o tempo
// lançado era recusado como futuro, ou caía no dia errado.
export const APP_TIME_ZONE = 'America/Sao_Paulo'

const day = new Intl.DateTimeFormat('en-CA', { timeZone: APP_TIME_ZONE })

// "Hoje" em AAAA-MM-DD.
export const todayIso = () => day.format(new Date())

// Dia (AAAA-MM-DD) de um instante ISO, em Brasília.
export const dayOf = (iso: string) => day.format(new Date(iso))
