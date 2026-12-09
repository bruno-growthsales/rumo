# Foto de perfil. O navegador manda já reduzida; aqui só confere tipo e tamanho.
class Avatar < ApplicationRecord
  TYPES = %w[image/png image/jpeg image/webp].freeze
  MAX_BYTES = 512.kilobytes
  # Assinatura dos primeiros bytes: o content-type do upload vem do cliente.
  MAGIC = { "image/png" => "\x89PNG".b, "image/jpeg" => "\xFF\xD8\xFF".b, "image/webp" => "RIFF".b }.freeze

  belongs_to :user

  validates :content_type, inclusion: { in: TYPES }
  validates :data, presence: true, length: { maximum: MAX_BYTES }
  validate :real_image

  def self.from_upload(file) = new(content_type: file.content_type, data: file.read)

  private
    def real_image
      head = data.to_s.b
      ok = MAGIC[content_type] && head.start_with?(MAGIC[content_type])
      ok &&= head[8, 4] == "WEBP" if content_type == "image/webp"
      errors.add(:data, :invalid) unless ok
    end
end
