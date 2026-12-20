module Props
  class Deferment
    attr_reader :deferred, :disabled

    def initialize(base, deferred = [])
      @deferred = deferred
      @base = base
      @disabled = false
    end

    def disable!
      @disabled = true
    end

    def refine_options(options, item = nil)
      options.clone
    end

    def extract_deferment_type(options, item)
      type, _ = [*options[:defer]]
      (Proc === type) ? type.call(item) : type
    end

    def handle(options, type, key, val, item = nil)
      return if !options[:defer]

      _, rest = [*options[:defer]]
      rest ||= {}

      placeholder = resolve(:placeholder, rest.fetch(:placeholder, {}), item, key, val)
      has_failed = rest.key?(:failed)

      request_path = @base.context.controller.request.fullpath
      path = @base.traveled_path.join(".")
      uri = ::URI.parse(request_path)
      qry = ::URI.decode_www_form(uri.query || "")
        .reject { |x| x[0] == "props_at" }
        .push(["props_at", path])

      uri.query = ::URI.encode_www_form(qry)

      deferral = {
        url: uri.to_s,
        path: path,
        type: type.to_s
      }

      if has_failed
        deferral[:failed] = resolve(:failed, rest[:failed], item, key, val)
      end

      @deferred.push(deferral)

      placeholder
    end

    private

    # A value given for the deferred node, either as is or as a lambda
    # called with the array element. A keyed element needs its key in the
    # value, so the id=xyz path can still find it.
    def resolve(name, value, item, key, val)
      value = value.call(item) if value.is_a?(Proc)
      keyed_element = key && val

      if keyed_element
        if !value.is_a?(Hash)
          raise ArgumentError.new("#{name} must be a Hash when key: is set")
        end

        value.merge(key => val)
      else
        value
      end
    end
  end
end
