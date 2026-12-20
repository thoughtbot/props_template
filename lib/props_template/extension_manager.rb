module Props
  class ExtensionManager
    # A cached fragment is stored after a line of the deferred and fragment
    # paths inside it, which is this when there are none.
    EMPTY_META_LINE = "[[],[]]\n".freeze

    attr_reader :base, :builder, :context, :cache, :partialer

    delegate :load_cache, to: :cache
    delegate :find_and_add_template, to: :partialer

    def initialize(base, defered = [], fragments = [])
      @base = base
      @context = base.context
      @builder = base.builder
      @fragment = Fragment.new(base, fragments)
      @deferment = Deferment.new(base, defered)
      @partialer = Partialer.new(base, context, builder)
      @cache = Cache.new(@context)
    end

    def disable_deferments
      @deferment.disable!
    end

    def deferred
      @deferment.deferred
    end

    def fragments
      @fragment.fragments
    end

    def has_extensions(options)
      options[:defer] || options[:cache] || options[:partial] || options[:key]
    end

    def handle(options, item_context = nil)
      return yield if !has_extensions(options)

      if (key = options[:key]) && item_context
        val = if item_context.respond_to? key
          item_context.send(key)
        elsif item_context.is_a? Hash
          item_context[key] || item_context[key.to_sym]
        end
      end

      deferment_type = @deferment.extract_deferment_type(options, item_context) if !@deferment.disabled

      if deferment_type
        placeholder = @deferment.handle(options, deferment_type, key, val, item_context)
        base.stream.push_value(placeholder)
        @fragment.handle(options, item_context)
      else
        handle_cache(options, item_context) do
          base.set_content! do
            if options[:partial]
              @fragment.handle(options, item_context)
              @partialer.handle(options, item_context)
            else
              yield
            end

            if key && val
              base.set!(key, val)
            end
          end
        end
      end
    end

    private

    def handle_cache(options, item)
      if options[:cache] && @cache.enabled?
        key, rest = Cache
          .normalize_options(options[:cache], item)

        # A miss renders into a writer of its own, so its JSON is added to
        # the output below like a hit's.
        state = @cache.cache(key, rest) do
          result = nil
          base.scoped_state { |stream, deferred_paths, fragment_paths|
            raw = base.capture_json { yield }
            meta = Oj.dump([deferred_paths, fragment_paths]).strip
            result = "#{meta}\n#{raw}"
          }
          result
        end

        # Nearly every fragment has no deferred or fragment paths, so the
        # empty line is skipped without being split off or parsed.
        if state.start_with?(EMPTY_META_LINE)
          raw_json = state.byteslice(EMPTY_META_LINE.bytesize..)
        else
          separator = state.byteindex("\n")
          next_deferred, next_fragments = Oj.load(state.byteslice(0, separator))
          deferred.push(*next_deferred)
          fragments.push(*next_fragments)
          raw_json = state.byteslice((separator + 1)..)
        end

        base.stream.push_value(RawJSON.new(raw_json))
      else
        yield
      end
    end
  end
end
